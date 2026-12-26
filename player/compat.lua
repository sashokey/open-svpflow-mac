local mp = require "mp"
---@type string?
local normal_graph
---@type number?, number?
local render_width, render_height
---@type string?
local viewport_key
local playback_ready = false
---@type {paused: boolean, waiting_for_viewport: boolean}?
local startup
local interpolation_suspended = false
local macos = mp.get_property("platform") == "darwin"
local session_config = os.getenv("OPEN_SVPFLOW_SESSION")
---@alias SessionHandle {fail: fun(message: string)}
---@type SessionHandle?
local local_session
---@type fun(message: string)
local fail_cli

if mp.get_property("options/autofit-larger", "") == "" then
    mp.set_property("options/autofit-larger", "100%x100%")
end

---@param width number?
---@param height number?
local function valid_size(width, height)
    return type(width) == "number" and type(height) == "number"
        and width >= 2 and height >= 2 and width < math.huge and height < math.huge
end

---@param width number
---@param height number
---@param rotation number?
---@return number, number
local function oriented_size(width, height, rotation)
    if type(rotation) == "number" and rotation % 180 == 90 then return height, width end
    return width, height
end

---@return PlayerGeometry
local function osd_dimensions()
    local osd = mp.get_property_native("osd-dimensions", {})
    if type(osd) == "table" then return osd end
    return {}
end

---@param scale number?
local function valid_scale(scale)
    return type(scale) == "number" and scale > 0 and scale < math.huge
end

---@param osd PlayerGeometry
local function viewport_matches_window(osd)
    if not macos or osd.par ~= 1 or not valid_size(osd.w, osd.h) then return true end
    local video = mp.get_property_native("video-out-params", {})
    if type(video) ~= "table" then return true end
    local display_width, display_height = video.dw or 0, video.dh or 0
    if not valid_size(display_width, display_height) then return true end
    local width, height = oriented_size(display_width, display_height, video.rotate)
    local window_scale = mp.get_property_number("current-window-scale", 0)
    local backing_scale = 1
    if mp.get_property_bool("options/hidpi-window-scale", false) then
        backing_scale = mp.get_property_number("display-hidpi-scale", 0)
    end
    if not valid_scale(window_scale) or not valid_scale(backing_scale) then return true end
    width = math.min(width, 16000)
    local osd_scale = (osd.w / width + osd.h / height) / 2
    local rounding = (backing_scale + 1) * (1 / width + 1 / height) / 2
    return math.abs(osd_scale - window_scale * backing_scale) <= rounding
end

---@param osd PlayerGeometry
---@param unscaled string
---@return number?, number?
local function rendered_size(osd, unscaled)
    if unscaled == "yes" then return nil, nil end
    if unscaled == "downscale-big" and valid_size(osd.w, osd.h) then return osd.w, osd.h end
    if valid_size(osd.w, osd.h) and type(osd.ml) == "number" and type(osd.mr) == "number"
        and type(osd.mt) == "number" and type(osd.mb) == "number" then
        local width = osd.w - osd.ml - osd.mr
        local height = osd.h - osd.mt - osd.mb
        if valid_size(width, height) then return width, height end
    end
    local target = mp.get_property_native("video-target-params", {})
    if type(target) == "table" and valid_size(target.w, target.h) then return target.w, target.h end
    return nil, nil
end

---@param axis string
---@param other string
---@param limit number
---@param other_limit number
---@param alignment integer
local function fitted_axis(axis, other, limit, other_limit, alignment)
    return ("min(%s,max(%d,trunc(min(%d,%d*%s/%s)/%d)*%d))")
        :format(axis, alignment, limit, other_limit, axis, other, alignment, alignment)
end

local function finish_startup()
    if not startup then return end
    local paused = startup.paused
    startup = nil
    if not paused then mp.set_property_native("pause", false) end
end

local function fail_startup()
    finish_startup()
    if local_session then
        local_session.fail("The interpolation filter could not start.")
    else
        fail_cli("The interpolation filter could not start.")
    end
end

---@return PlayerGeometry
local function track_geometry()
    local video = mp.get_property_number("vid")
    local tracks = mp.get_property_native("track-list", {})
    if type(tracks) ~= "table" then return {} end
    ---@type PlayerGeometry
    local params = {}
    for _, track in ipairs(tracks) do
        if type(track) == "table" and track.type == "video" and (not video or track.id == video) then
            local width, height = track["demux-w"], track["demux-h"]
            if type(width) ~= "number" or type(height) ~= "number" then return {} end
            params.w, params.h = width, height
            if not valid_size(params.w, params.h) or params.w % 2 ~= 0 or params.h % 2 ~= 0 then break end
        end
    end
    return params
end

---@param filters PlayerFilter[]?
---@return PlayerFilter[]?
local function checked_filters(filters)
    if type(filters) ~= "table" then return nil end
    for _, filter in ipairs(filters) do
        if type(filter) ~= "table"
            or (filter.enabled ~= nil and type(filter.enabled) ~= "boolean")
            or (filter.name ~= nil and type(filter.name) ~= "string")
            or (filter.label ~= nil and type(filter.label) ~= "string")
            or (filter.params ~= nil and type(filter.params) ~= "table") then
            return nil
        end
    end
    return filters
end

local function unlimited_frames()
    local frames = mp.get_property_number("options/frames", -1)
    return type(frames) == "number" and frames < 0
end

---@param graph string
---@return string?
local function full_chroma_graph(graph)
    local available = graph:match("pix_fmts=([^:]+)")
    if type(available) ~= "string" then return nil end
    ---@type fun(): string?
    local next_format = available:gmatch("[^|]+")
    ---@type string[]
    local formats = {}
    for format in next_format do
        if format and format:match("^yuv444p") then formats[#formats + 1] = format end
    end
    if #formats == 0 then return nil end
    return (graph:gsub("pix_fmts=[^:]+", "pix_fmts=" .. table.concat(formats, "|")))
end

---@param reset boolean
---@param activate? boolean
local function configure(reset, activate)
    local filters = checked_filters(mp.get_property_native("vf", {}))
    if not filters then
        if activate then fail_startup() end
        return
    end
    ---@type PlayerFilter?, PlayerFilter?
    local input, interpolation
    local preceding, following = false, false
    for _, filter in ipairs(filters) do
        if filter.label == "svp-input" then
            input = filter
        elseif filter.label == "svp-interpolate" then
            interpolation = filter
        elseif filter.enabled ~= false then
            if input then following = true else preceding = true end
        end
    end
    if not input or input.enabled == false or not input.params
        or type(input.params.graph) ~= "string" or activate and not interpolation then
        if activate then fail_startup() end
        return
    end
    local graph = normal_graph or input.params.graph
    normal_graph = graph
    local params = not reset and mp.get_property_native("video-dec-params")
    if type(params) ~= "table" then
        if not reset and not activate then return end
        params = track_geometry()
    end
    local width, height = params.w, params.h
    local sized = valid_size(width, height)
    local full_chroma = preceding or not sized or width % 2 ~= 0 or height % 2 ~= 0
    if full_chroma then
        local full = full_chroma_graph(graph)
        if not full then
            if activate then fail_startup() end
            return
        end
        graph = full
    end
    if render_width and render_height and not following and mp.get_property("options/video-crop", "") == "" and sized then
        local rotation = mp.get_property_number("video-out-params/rotate", 0)
        local target_width, target_height = oriented_size(render_width, render_height, rotation)
        if preceding or width > target_width or height > target_height then
            local alignment = full_chroma and 1 or 2
            local w = fitted_axis("iw", "ih", target_width, target_height, alignment)
            local h = fitted_axis("ih", "iw", target_height, target_width, alignment)
            local scale = ("scale=w='%s':h='%s'"):format(w, h)
            graph = string.gsub(graph, "^scale=w=iw:h=ih", scale)
        end
    end
    local restore = reset and interpolation_suspended and interpolation ~= nil and interpolation.enabled == false
    local probe = reset and interpolation ~= nil and (interpolation.enabled ~= false or restore)
        and sized and not following
        and mp.get_property_bool("seekable", false) and not mp.get_property_bool("partially-seekable", false)
        and unlimited_frames()
        and mp.get_property("options/video-unscaled", "no") ~= "yes"
        and mp.get_property("options/video-crop", "") == ""
    if probe and mp.get_property("options/vo") == "null" then
        local osd = osd_dimensions()
        probe = valid_size(osd.w, osd.h)
    end
    if probe then
        startup = {paused = mp.get_property_bool("pause", false), waiting_for_viewport = true}
        mp.set_property_native("pause", true)
        interpolation.enabled = false
    elseif activate or restore then
        interpolation.enabled = true
        if activate then startup.waiting_for_viewport = false end
    end
    if input.params.graph ~= graph or probe or activate or restore then
        if render_width then
            mp.set_property_native("file-local-options/auto-window-resize", false)
        end
        input.params.graph = graph
        if not mp.set_property_native("vf", filters) then
            if probe or activate or restore then fail_startup() end
            return
        end
        if probe or activate or restore then interpolation_suspended = probe end
    end
end

---@type PlayerTimer
local resize_timer
resize_timer = mp.add_timeout(0.25, function()
    local activate = startup and startup.waiting_for_viewport
    local osd = osd_dimensions()
    local unscaled = mp.get_property("options/video-unscaled", "no")
    local crop = mp.get_property("options/video-crop", "")
    local fullscreen = mp.get_property_bool("fullscreen", false)
    if type(unscaled) ~= "string" or type(crop) ~= "string" then
        if activate then fail_startup() end
        return
    end
    ---@type string?
    local key
    if valid_size(osd.w, osd.h) then
        key = table.concat({osd.w, osd.h, unscaled, crop, tostring(fullscreen)}, ":")
        if key == viewport_key and not activate then return end
    end
    local width, height = rendered_size(osd, unscaled)
    if not width and unscaled ~= "yes" and not activate then return end
    if width and not activate and not fullscreen and crop == "" and not viewport_matches_window(osd) then
        resize_timer:resume()
        return
    end
    viewport_key = key
    render_width, render_height = width, height
    configure(false, activate)
end, true)

local function schedule_resize()
    if not playback_ready then return end
    resize_timer:kill()
    resize_timer:resume()
end

local function reset_size()
    finish_startup()
    playback_ready = false
    resize_timer:kill()
    render_width, render_height = nil, nil
    viewport_key = nil
end

mp.add_hook("on_preloaded", 50, function()
    reset_size()
    configure(true)
end)
mp.register_event("video-reconfig", function() configure(false) end)
mp.register_event("playback-restart", function()
    playback_ready = true
    if startup and not startup.waiting_for_viewport then
        finish_startup()
        return
    end
    schedule_resize()
end)
mp.register_event("end-file", reset_size)
mp.observe_property("video-target-params/w", "number", schedule_resize)
mp.observe_property("video-target-params/h", "number", schedule_resize)
mp.observe_property("osd-dimensions", "native", schedule_resize)
mp.observe_property("fullscreen", "bool", schedule_resize)
mp.observe_property("options/video-unscaled", "string", schedule_resize)
mp.observe_property("options/video-crop", "string", schedule_resize)

local json = require "mp.utils"
local report_directory = os.getenv("OPEN_SVPFLOW_GRAPH_DIR")
local cli_attempt = 0
local cli_started = false
local cli_failed = false

---@return {target_fps?: number, message?: string}
local function read_cli_report()
    if not report_directory then return {} end
    local file = io.open(report_directory .. "/graph-" .. cli_attempt .. ".json", "r")
    if not file then return {} end
    local raw = file:read("*a")
    file:close()
    if not raw then return {} end
    local report = json.parse_json(raw)
    if type(report) ~= "table" then return {} end
    ---@type JsonValue
    local target = report.target_fps
    return {
        target_fps = type(target) == "number" and target > 0 and target < math.huge and target or nil,
        message = type(report.message) == "string" and report.message or nil,
    }
end

fail_cli = function(message)
    if cli_failed then return end
    cli_failed = true
    io.stderr:write("Open SVPflow: " .. (read_cli_report().message or message) .. "\n")
    mp.commandv("quit", 2)
end

---@param filters PlayerFilter[]?
local function cli_filter_active(filters)
    local checked = checked_filters(filters)
    if not checked then return false end
    for _, filter in ipairs(checked) do
        if filter.label == "svp-interpolate" and filter.name == "vapoursynth" and filter.enabled ~= false then
            return true
        end
    end
    return false
end

if report_directory and not session_config then
    mp.enable_messages("error")
    mp.register_event("log-message", function(event)
        if type(event.prefix) == "string" and event.prefix:find("vapoursynth", 1, true) then
            fail_cli("The interpolation filter could not process this video.")
        end
    end)
    mp.register_event("playback-restart", function()
        if startup then return end
        if cli_filter_active(mp.get_property_native("vf"))
            and read_cli_report().target_fps and type(mp.get_property_native("video-out-params")) == "table" then
            cli_started = true
        else
            fail_cli("The selected source did not produce an interpolated video frame.")
        end
    end)
    mp.observe_property("vf", "native", function(_, filters)
        if cli_started and not cli_filter_active(filters) then
            fail_cli("The interpolation filter failed or was disabled")
        end
    end)
    mp.register_event("end-file", function(event)
        if (event.reason == "error" or event.reason == "eof" and not cli_started) then
            fail_cli("The selected source did not produce an interpolated video frame.")
        end
        cli_started = false
    end)
end

mp.add_hook("on_load", 50, function()
    if report_directory and not session_config then
        cli_attempt = cli_attempt + 1
        cli_started = false
        local file = io.open(report_directory .. "/cli-attempt", "w")
        if not file then
            fail_cli("The interpolation filter could not process this video.")
            return
        end
        file:write(tostring(cli_attempt))
        file:close()
    end
end)

---@param value JsonValue
---@return string
local function session_string(value)
    assert(type(value) == "string" and value ~= "" and not value:find("\0", 1, true), "Invalid playback session field")
    return value
end

---@class (exact) SessionOptions
---@field identity string
---@field runtime string
---@field state string
---@field quality string
---@field playlist string
---@field plugins string
---@field graph string
---@field normalizer string
---@field application? string
---@field defaults JsonObject

if session_config then
    local data = json.parse_json(session_config)
    assert(type(data) == "table" and type(data.defaults) == "table", "Invalid playback session")
    local path = session_string(data.module)
    ---@type table<string|integer, JsonValue>
    local defaults = data.defaults
    assert(next(defaults) or json.format_json(defaults) == "{}", "Invalid playback session defaults")
    for key in pairs(defaults) do
        assert(type(key) == "string", "Invalid playback session defaults")
    end
    ---@type SessionOptions
    local config = {
        identity = session_string(data.identity), runtime = session_string(data.runtime),
        state = session_string(data.state), quality = session_string(data.quality),
        playlist = session_string(data.playlist),
        plugins = session_string(data.plugins), graph = session_string(data.graph),
        normalizer = session_string(data.normalizer), defaults = data.defaults,
    }
    if data.application ~= nil then config.application = session_string(data.application) end
    ---@type fun(config: SessionOptions, active: fun(): boolean): SessionHandle
    local open_session = assert(loadfile(path))()
    assert(type(open_session) == "function", "Invalid playback module")
    local session = open_session(config, function() return startup ~= nil end)
    assert(type(session) == "table" and type(session.fail) == "function", "Invalid playback module result")
    local_session = session
end
