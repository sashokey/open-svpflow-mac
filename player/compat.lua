local mp = require "mp"
local normal_graph
local render_width, render_height
local viewport_key
local playback_ready = false
local startup
local interpolation_suspended = false
local macos = mp.get_property("platform") == "darwin"
local session_config = os.getenv("OPEN_SVPFLOW_SESSION")
local local_session
local fail_cli

if mp.get_property("options/autofit-larger", "") == "" then
    mp.set_property("options/autofit-larger", "100%x100%")
end

local function valid_size(width, height)
    return type(width) == "number" and type(height) == "number"
        and width >= 2 and height >= 2 and width < math.huge and height < math.huge
end

local function viewport_matches_window(osd)
    if not macos or osd.par ~= 1 or not valid_size(osd.w, osd.h) then return true end
    local video = mp.get_property_native("video-out-params", {})
    local width, height = video.dw, video.dh
    local window_scale = mp.get_property_number("current-window-scale", 0)
    local backing_scale = 1
    if mp.get_property_bool("options/hidpi-window-scale", false) then
        backing_scale = mp.get_property_number("display-hidpi-scale", 0)
    end
    if not valid_size(width, height) or not (window_scale > 0 and window_scale < math.huge)
        or not (backing_scale > 0 and backing_scale < math.huge) then return true end
    if (video.rotate or 0) % 180 == 90 then width, height = height, width end
    width = math.min(width, 16000)
    local osd_scale = (osd.w / width + osd.h / height) / 2
    local rounding = (backing_scale + 1) * (1 / width + 1 / height) / 2
    return math.abs(osd_scale - window_scale * backing_scale) <= rounding
end

local function rendered_size(osd, unscaled)
    if unscaled == "yes" then return end
    if unscaled == "downscale-big" and valid_size(osd.w, osd.h) then return osd.w, osd.h end
    if valid_size(osd.w, osd.h) and osd.ml and osd.mr and osd.mt and osd.mb then
        local width = osd.w - osd.ml - osd.mr
        local height = osd.h - osd.mt - osd.mb
        if valid_size(width, height) then return width, height end
    end
    local target = mp.get_property_native("video-target-params", {})
    if valid_size(target.w, target.h) then return target.w, target.h end
end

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

local function configure(reset, activate)
    local filters = mp.get_property_native("vf", {})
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
    if not input or input.enabled == false or not input.params or not input.params.graph or activate and not interpolation then
        if activate then fail_startup() end
        return
    end
    normal_graph = normal_graph or input.params.graph
    local params = not reset and mp.get_property_native("video-dec-params")
    if not reset and not activate and not params then return end
    if not params then
        local video = mp.get_property_number("vid")
        for _, track in ipairs(mp.get_property_native("track-list", {})) do
            if track.type == "video" and (not video or track.id == video) then
                params = {w = track["demux-w"], h = track["demux-h"]}
                if not params.w or not params.h or params.w <= 0 or params.h <= 0 or params.w % 2 ~= 0 or params.h % 2 ~= 0 then
                    break
                end
            end
        end
    end
    local width, height = params and params.w, params and params.h
    local graph = normal_graph
    local full_chroma = preceding or not valid_size(width, height) or width % 2 ~= 0 or height % 2 ~= 0
    if full_chroma then
        local formats = {}
        for format in normal_graph:match("pix_fmts=([^:]+)"):gmatch("[^|]+") do
            if format:match("^yuv444p") then formats[#formats + 1] = format end
        end
        graph = normal_graph:gsub("pix_fmts=[^:]+", "pix_fmts=" .. table.concat(formats, "|"))
    end
    local target_width, target_height = render_width, render_height
    if target_width and not following and mp.get_property("options/video-crop", "") == "" and valid_size(width, height) then
        if mp.get_property_number("video-out-params/rotate", 0) % 180 == 90 then
            target_width, target_height = target_height, target_width
        end
        if preceding or width > target_width or height > target_height then
            local alignment = full_chroma and 1 or 2
            local w = fitted_axis("iw", "ih", target_width, target_height, alignment)
            local h = fitted_axis("ih", "iw", target_height, target_width, alignment)
            local scale = ("scale=w='%s':h='%s'"):format(w, h)
            graph = graph:gsub("^scale=w=iw:h=ih", scale)
        end
    end
    local restore = reset and interpolation_suspended and interpolation and interpolation.enabled == false
    local probe = reset and interpolation and (interpolation.enabled ~= false or restore)
        and valid_size(width, height) and not following
        and mp.get_property_bool("seekable", false) and not mp.get_property_bool("partially-seekable", false)
        and mp.get_property_number("options/frames", -1) < 0
        and mp.get_property("options/video-unscaled", "no") ~= "yes"
        and mp.get_property("options/video-crop", "") == ""
    if probe and mp.get_property("options/vo") == "null" then
        local osd = mp.get_property_native("osd-dimensions", {})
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

local resize_timer
resize_timer = mp.add_timeout(0.25, function()
    local activate = startup and startup.waiting_for_viewport
    local osd = mp.get_property_native("osd-dimensions", {})
    local unscaled = mp.get_property("options/video-unscaled", "no")
    local crop = mp.get_property("options/video-crop", "")
    local fullscreen = mp.get_property_bool("fullscreen", false)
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

local function read_cli_report()
    local file = io.open(report_directory .. "/graph-" .. cli_attempt .. ".json", "r")
    if not file then return {} end
    local report = json.parse_json(file:read("*a"))
    file:close()
    return report or {}
end

fail_cli = function(message)
    if cli_failed then return end
    cli_failed = true
    io.stderr:write("Open SVPflow: " .. (read_cli_report().message or message) .. "\n")
    mp.commandv("quit", 2)
end

local function cli_filter_active(filters)
    for _, filter in ipairs(filters or {}) do
        if filter.label == "svp-interpolate" and filter.name == "vapoursynth" and filter.enabled ~= false then
            return true
        end
    end
    return false
end

if report_directory and not session_config then
    mp.enable_messages("error")
    mp.register_event("log-message", function(event)
        if event.prefix:find("vapoursynth", 1, true) then
            fail_cli("The interpolation filter could not process this video.")
        end
    end)
    mp.register_event("playback-restart", function()
        if startup then return end
        if cli_filter_active(mp.get_property_native("vf"))
            and read_cli_report().target_fps and mp.get_property_native("video-out-params") then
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

if session_config then
    local config = assert(json.parse_json(session_config))
    local_session = assert(loadfile(config.module))()(config, function() return startup ~= nil end)
end
