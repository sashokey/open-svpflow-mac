local mp = require "mp"
local utils = require "mp.utils"
local property = "user-data/open-svpflow/"
local maximum_document_size = 131072
local buffer_options = {{"buffered_frames", "buffered-frames", 9999}, {"concurrent_frames", "concurrent-frames", 99}}
local queue_modes = {append = true, replace = true, ask = true}
local presentation_modes = {quit_app = true, menu_bar = true, keep_open = true}

local function finite(value)
    if type(value) == "number" and value > -math.huge and value < math.huge then return value end
end

local function video_title(value)
    if type(value) ~= "string" then return "" end
    if value:find("://", 1, true) then value = value:match("^[^?#]+") or "" end
    local title = (value:match("[^/]+$") or ""):gsub("%c", ""):match("^%s*(.-)%s*$")
    local length = math.min(#title, 512)
    while length > 0 and length < #title do
        local next_byte = title:byte(length + 1)
        if next_byte < 128 or next_byte >= 192 then break end
        length = length - 1
    end
    return title:sub(1, length)
end

local function read_json(path)
    local info = utils.file_info(path)
    if not info or not info.is_file then return nil end
    local file = io.open(path, "rb")
    if not file then return nil end
    local raw = file:read(maximum_document_size + 1)
    file:close()
    if not raw or #raw > maximum_document_size then return nil end
    return utils.parse_json(raw)
end

local function write_json(path, value)
    local file = io.open(path, "wb")
    if not file then return false end
    local wrote = file:write(utils.format_json(value))
    local closed = file:close()
    return wrote and closed
end

local function remove_session_files(runtime, attempt)
    local configuration = runtime .. "/configuration"
    os.remove(configuration .. "/mpv")
    os.remove(configuration .. "/vapoursynth/vapoursynth.toml")
    os.remove(configuration .. "/vapoursynth")
    os.remove(configuration)
    os.remove(runtime .. "/graph-" .. attempt .. ".json")
    os.remove(runtime .. "/mpv.sock")
    local bundle = runtime .. "/mpv.app"
    os.remove(bundle .. "/Contents/MacOS/mpv")
    os.remove(bundle .. "/Contents/MacOS")
    os.remove(bundle .. "/Contents/Info.plist")
    os.remove(bundle .. "/Contents")
    os.remove(bundle)
    local marker = runtime .. "/owner.json"
    local owner = read_json(marker)
    os.remove(marker)
    if os.remove(runtime) then return true end
    if owner then write_json(marker, owner) end
    return false
end

local function with_defaults(value, defaults)
    local result = {}
    for key, base in pairs(defaults) do result[key] = base end
    for key, item in pairs(value) do
        if type(item) == "table" and type(result[key]) == "table" then
            result[key] = with_defaults(item, result[key])
        else
            result[key] = item
        end
    end
    return result
end

local function normalized_controls(value, defaults)
    local result = with_defaults(value, defaults)
    result.schema = nil
    for _, key in ipairs({"buffered_frames", "concurrent_frames", "mv_refine"}) do
        if type(result[key]) == "string" and result[key]:match("^%d+$") then result[key] = tonumber(result[key]) end
    end
    return result
end

local function same_values(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then return left == right end
    for key, value in pairs(left) do
        if not same_values(value, right[key]) then return false end
    end
    for key in pairs(right) do
        if left[key] == nil then return false end
    end
    return true
end

local function playback_buffers(document, defaults)
    if document.schema ~= 2 then return document end
    local fields = type(document.interpolation) == "table" and document.interpolation or {}
    local legacy = document.legacy
    if type(legacy) == "table" and type(legacy.controls) == "table" and type(legacy.settings) == "table"
        and same_values(normalized_controls(fields, defaults), normalized_controls(legacy.controls, defaults)) then
        return legacy.settings
    end
    return fields
end

return function(config, viewport_active)
    local quality = assert(loadfile(config.quality))().new()
    local active, played, failed = false, false, false
    local attempt, loading_entry = 0, nil
    local start_request, last_drop, playback
    local pending_asks, ask_sequence = {}, 0
    local queued_drops = {}
    local apply_drop
    local after_start = "quit_app"

    local function inspect_settings()
        local path = config.state .. "/settings.json"
        local info = utils.file_info(path)
        if info and not info.is_file then return nil, "Settings must be a regular file" end
        local file, err, errno = io.open(path, "rb")
        if not file then
            if errno == 2 then return '{"schema":2}', {} end
            return nil, err
        end
        local raw = file:read(maximum_document_size + 1)
        file:close()
        if not raw or #raw > maximum_document_size then
            return nil, "Settings document is too large or empty"
        end
        local document = utils.parse_json(raw)
        if type(document) ~= "table" then return nil, "The saved interpolation settings could not be read." end
        if document.schema ~= nil and document.schema ~= 1 and document.schema ~= 2 then
            return nil, "Unsupported settings schema"
        end
        local choices = document.preferences
        if choices ~= nil then
            if document.schema ~= 2 or type(choices) ~= "table" then return nil, "Unknown preferences settings" end
            if choices.new_files ~= nil and not queue_modes[choices.new_files] then return nil, "Unsupported new-file behavior" end
            if choices.after_start ~= nil and not presentation_modes[choices.after_start] then return nil, "Unsupported after-start behavior" end
            for key in pairs(choices) do
                if key ~= "new_files" and key ~= "after_start" then return nil, "Unknown preferences settings" end
            end
        end
        return raw, document
    end

    local function preferences(document)
        return type(document.preferences) == "table" and document.preferences or {}
    end

    local function snapshot(status)
        local result = {ok = true, status = status or (active and "started" or "idle"), after_start = after_start}
        if active then result.playback = playback end
        local pending = pending_asks[1]
        if pending then result.status, result.files, result.ask_id = "ask", pending.files, pending.id end
        return result
    end

    local function publish()
        mp.set_property_native(property .. "status", snapshot())
    end

    local function reply(id, value)
        if id then mp.set_property_native(property .. "reply", {id = id, result = value}) end
    end

    local function notify_launcher()
        if config.application then
            mp.command_native_async({
                name = "subprocess", playback_only = false, detach = true,
                args = {"/usr/bin/open", "-a", config.application, "--args", "--session-event"},
            }, function() end)
        end
    end

    local function report()
        return read_json(config.runtime .. "/graph-" .. attempt .. ".json") or {}
    end

    local function fail(message)
        if failed then return end
        failed, active = true, false
        local graph = report()
        local failure = {
            ok = false, status = "error", message = graph.message or message,
            failure_id = config.identity .. "-" .. attempt, after_start = after_start,
            file_title = video_title(mp.get_property("path")), rate_error = graph.rate_error == true,
        }
        local temporary = config.state .. "/.error-" .. config.identity
        if write_json(temporary, failure) then os.rename(temporary, config.state .. "/event.json") end
        os.remove(temporary)
        mp.set_property_native(property .. "status", failure)
        if start_request then reply(start_request.id, failure) end
        notify_launcher()
        mp.commandv("quit", 2)
    end

    local function filter_active(filters)
        for _, filter in ipairs(filters or {}) do
            if filter.label == "svp-interpolate" and filter.name == "vapoursynth" and filter.enabled ~= false then return true end
        end
        return false
    end

    local function configure_file()
        os.remove(config.runtime .. "/graph-" .. attempt .. ".json")
        attempt = attempt + 1
        active, playback = false, nil
        quality:reset()
        local raw, document = inspect_settings()
        if not raw then fail(document); return end
        after_start = preferences(document).after_start or "quit_app"
        local settings = playback_buffers(document, config.defaults)
        local params = {file = config.graph, ["user-data"] = utils.format_json({
            schema = 2, plugins = config.plugins, document = raw, attempt = attempt,
        })}
        for _, option in ipairs(buffer_options) do
            local value = tonumber(settings[option[1]])
            if value and value >= 1 and value <= option[3] and value % 1 == 0 then
                params[option[2]] = tostring(value)
            end
        end
        local filters = {}
        for _, filter in ipairs(mp.get_property_native("vf", {})) do
            if filter.label ~= "svp-input" and filter.label ~= "svp-interpolate" then filters[#filters + 1] = filter end
        end
        filters[#filters + 1] = {label = "svp-input", name = "lavfi", enabled = true, params = {graph = config.normalizer}}
        filters[#filters + 1] = {label = "svp-interpolate", name = "vapoursynth", enabled = true, params = params}
        if not mp.set_property_native("vf", filters) then fail("The interpolation filter could not start."); return end
        mp.set_property_native("hr-seek-framedrop", false)
        publish()
    end

    local function sample()
        if not active then return end
        local drop = mp.get_property("options/framedrop", "no")
        local refresh = finite(mp.get_property_number("display-fps"))
        local filtered = finite(mp.get_property_number("estimated-vf-fps"))
        local paused = mp.get_property_bool("pause", false)
        local values = {
            paused = paused,
            seeking = mp.get_property_bool("seeking", false) or mp.get_property_bool("paused-for-cache", false),
            avsync = finite(mp.get_property_number("avsync")),
        }
        if drop:find("vo", 1, true) then values.output_drops = finite(mp.get_property_number("frame-drop-count")) end
        if drop:find("decoder", 1, true) then values.decoder_drops = finite(mp.get_property_number("decoder-frame-drop-count")) end
        if mp.get_property_bool("display-sync-active", false) then values.display_delays = finite(mp.get_property_number("vo-delayed-frame-count")) end
        local current = quality:sample(values, mp.get_time())
        local title = video_title(mp.get_property("media-title"))
        current.title = title ~= "" and title or video_title(mp.get_property("path"))
        current.interpolation, current.target_fps, current.paused = true, playback.target_fps, paused
        current.display_limited = refresh and refresh > 0 and filtered
            and filtered * mp.get_property_number("speed", 1) > refresh * 1.02 or false
        playback = current
        publish()
    end

    local function opened()
        if failed or viewport_active() then return end
        if not filter_active(mp.get_property_native("vf")) then fail("The interpolation filter failed or was disabled"); return end
        local target = finite(report().target_fps)
        if not target or target <= 0 or not mp.get_property_native("video-out-params") then
            fail("The selected source did not produce an interpolated video frame.")
            return
        end
        if playback and playback.target_fps ~= target then quality:reset() end
        active, played, playback = true, true, {target_fps = target}
        sample()
        if start_request and (start_request.entry == nil or start_request.entry == loading_entry) then
            reply(start_request.id, snapshot("started"))
            start_request = nil
        end
        while not failed and not start_request and #queued_drops > 0 do
            apply_drop(table.remove(queued_drops, 1))
        end
    end

    local function quit_if_idle(idle)
        if idle and played and not failed and not start_request and #pending_asks == 0 then mp.commandv("quit") end
    end

    local function open_files(files, action, id, ask_id)
        local pending = pending_asks[1]
        if ask_id then
            if not pending or pending.id ~= ask_id then
                local result = snapshot()
                result.stale_ask = true
                reply(id, result)
                return
            end
            files = pending.files
        end
        if action == "cancel" then
            if pending then table.remove(pending_asks, 1) end
            publish()
            reply(id, snapshot(active and "queued" or "idle"))
            quit_if_idle(mp.get_property_bool("idle-active", false))
            return
        end
        if failed then return end
        if #files == 0 then reply(id, {ok = false, status = "error", message = "Choose at least one movie"}); return end
        local raw, document = inspect_settings()
        if not raw then
            if id then reply(id, {ok = false, status = "error", message = document}) else fail(document) end
            return
        end
        local choices = preferences(document)
        after_start = choices.after_start or "quit_app"
        local selected = action == "auto" and (choices.new_files or "append") or action
        local has_playlist = mp.get_property_number("playlist-count", 0) > 0
        if has_playlist and selected == "ask" then
            ask_sequence = ask_sequence + 1
            pending_asks[#pending_asks + 1] = {files = files, id = config.identity .. "-" .. ask_sequence}
            publish()
            reply(id, snapshot())
            if not id and not pending then notify_launcher() end
            return
        end
        local acknowledges = pending and (ask_id or action ~= "auto" and same_values(pending.files, files))
        if acknowledges then
            table.remove(pending_asks, 1)
        end
        local replace = not has_playlist or selected == "replace"
        local starts = replace or acknowledges and mp.get_property_bool("idle-active", false)
        local mode = replace and "replace" or starts and "append-play" or "append"
        local loaded, err = mp.command_native({"loadfile", files[1], mode})
        if err then fail("mpv could not open the selected movie."); return end
        for index = 2, #files do mp.commandv("loadfile", files[index], "append") end
        if starts then
            start_request = {id = id, entry = type(loaded) == "table" and loaded.playlist_entry_id or nil}
        else
            reply(id, snapshot("queued"))
        end
        publish()
    end

    apply_drop = function(data)
        local extensions = mp.get_property_native("options/sub-auto-exts", {})
        local subtitles = {}
        if type(extensions) == "string" then
            for ext in extensions:gmatch("[^,]+") do subtitles[ext:lower()] = true end
        else
            for _, ext in ipairs(extensions) do subtitles[ext:lower()] = true end
        end
        local videos = {}
        for _, path in ipairs(data.files) do
            local ext = path:match("%.([^./]+)$") or ""
            if subtitles[ext:lower()] then
                mp.commandv("sub-add", path, "select")
            else
                local info = utils.file_info(path)
                if path == "" or path:find("%c") or not info or not info.is_file then
                    fail("A readable local movie file is required: " .. path)
                    return
                end
                videos[#videos + 1] = path
            end
        end
        if #videos > 0 then open_files(videos, "auto") end
    end

    local function dropped(_, data)
        if type(data) ~= "table" or not data.files or #data.files == 0 or data.time == last_drop then return end
        last_drop = data.time
        if not start_request then
            apply_drop(data)
        elseif #queued_drops < 32 then
            queued_drops[#queued_drops + 1] = data
        else
            fail("Too many file-open requests are pending")
        end
    end

    mp.register_script_message("open-svpflow-open", function(raw)
        local request = utils.parse_json(raw)
        if type(request) == "table" and type(request.id) == "string" and type(request.files) == "table"
            and (request.ask_id == nil or type(request.ask_id) == "string") then
            open_files(request.files, request.action, request.id, request.ask_id)
        end
    end)
    mp.add_hook("on_load", 50, configure_file)
    mp.register_event("start-file", function(event) loading_entry = event.playlist_entry_id end)
    mp.register_event("playback-restart", opened)
    mp.register_event("seek", function()
        quality:reset()
        sample()
    end)
    mp.register_event("end-file", function(event)
        if event.reason == "error" then
            fail("mpv could not decode or process the selected movie")
        elseif event.reason == "eof" and not active then
            fail("The selected source did not produce an interpolated video frame.")
        end
        active, playback = false, nil
        quality:reset()
        if not failed then publish() end
    end)
    mp.register_event("shutdown", function()
        if not remove_session_files(config.runtime, attempt) then return end
        local record = read_json(config.state .. "/session.json")
        if type(record) == "table" and record.identity == config.identity then os.remove(config.state .. "/session.json") end
    end)
    mp.observe_property("idle-active", "bool", function(_, idle) quit_if_idle(idle) end)
    mp.observe_property("vf", "native", function(_, filters)
        if active and not viewport_active() and not filter_active(filters) then fail("The interpolation filter failed or was disabled") end
    end)
    mp.observe_property("dropped-files", "native", dropped)
    mp.observe_property("pause", "bool", sample)
    mp.enable_messages("error")
    mp.register_event("log-message", function(event)
        if event.prefix:find("vapoursynth", 1, true) then fail("The interpolation filter could not process this video.") end
    end)
    mp.add_periodic_timer(2, sample)
    mp.add_timeout(20, function()
        if not played and not start_request and not failed then mp.commandv("quit", 2) end
    end)
    publish()
    mp.set_property(property .. "identity", config.identity)
    return {fail = fail}
end
