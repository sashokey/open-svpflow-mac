local mp = require "mp"
local utils = require "mp.utils"
local property = "user-data/open-svpflow/"
local maximum_document_size = 131072
local maximum_media_files = 4096
local buffer_options = {
    {key = "buffered_frames", parameter = "buffered-frames", maximum = 9999},
    {key = "concurrent_frames", parameter = "concurrent-frames", maximum = 99},
}

---@class PlaybackConfig
---@field state string
---@field runtime string
---@field identity string
---@field quality string
---@field playlist string
---@field graph string
---@field plugins string
---@field normalizer string
---@field defaults JsonObject
---@field application? string

---@class PlaybackSession
---@field fail fun(message: string)

---@alias PlaybackAction "auto"|"append"|"replace"|"cancel"
---@alias PlaybackPresentation "quit_app"|"menu_bar"|"keep_open"
---@alias PlaybackQueueMode "append"|"replace"|"ask"

---@class PlaybackSettings
---@field raw string
---@field document JsonObject
---@field after_start PlaybackPresentation
---@field new_files PlaybackQueueMode

---@class PlaybackSnapshot
---@field ok true
---@field status "idle"|"started"|"queued"|"ask"
---@field after_start PlaybackPresentation
---@field playback? PlaybackStats
---@field files? string[]
---@field ask_id? string
---@field stale_ask? boolean

---@class PlaybackError
---@field ok false
---@field status "error"
---@field message string
---@field failure_id? string
---@field recorded? boolean
---@field after_start? PlaybackPresentation
---@field file_title? string
---@field rate_error? boolean

---@param value JsonValue
---@return number?
local function finite(value)
    if type(value) == "number" and value > -math.huge and value < math.huge then return value end
    return nil
end

---@param value string?
---@return string
local function video_title(value)
    if type(value) ~= "string" then return "" end
    if value:find("://", 1, true) then value = value:match("^[^?#]+") or "" end
    local name = value:match("[^/]+$") or ""
    local title = name:gsub("%c", ""):match("^%s*(.-)%s*$") or ""
    local length = math.min(#title, 512)
    while length > 0 and length < #title do
        local next_byte = title:byte(length + 1)
        if next_byte < 128 or next_byte >= 192 then break end
        length = length - 1
    end
    return title:sub(1, length)
end

---@param value JsonValue
---@return JsonObject?
local function object(value)
    if type(value) ~= "table" then return nil end
    local metadata = getmetatable(value)
    if metadata and metadata.type == "ARRAY" then return nil end
    for key in pairs(value) do
        if type(key) ~= "string" then return nil end
    end
    return value
end

---@param file file*
---@return string?
local function read_and_close(file)
    local raw = file:read(maximum_document_size + 1)
    file:close()
    if type(raw) ~= "string" or #raw > maximum_document_size then return nil end
    return raw
end

---@param path string
---@return string?
local function read_document(path)
    local info = utils.file_info(path)
    if not info or not info.is_file then return nil end
    local file = io.open(path, "rb")
    if not file then return nil end
    return read_and_close(file)
end

---@param path string
---@return JsonObject?
local function read_json(path)
    local raw = read_document(path)
    if not raw then return nil end
    return object(utils.parse_json(raw))
end

---@param path string
---@param raw string
---@return boolean
local function write_document(path, raw)
    local file = io.open(path, "wb")
    if not file then return false end
    local wrote = file:write(raw)
    local closed = file:close()
    return wrote ~= nil and closed == true
end

---@param runtime string
---@param attempt integer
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
    local owner = read_document(marker)
    if owner then os.remove(marker) end
    if os.remove(runtime) then return true end
    if owner then write_document(marker, owner) end
    return false
end

---@param key string|integer
---@param value JsonValue
---@param base JsonValue
---@param root? boolean
---@return JsonValue
local function control_value(key, value, base, root)
    if value == nil then value = base end
    if root and (key == "buffered_frames" or key == "concurrent_frames" or key == "mv_refine")
        and type(value) == "string" and value:match("^%d+$") then
        return tonumber(value)
    end
    return value
end

---@param left JsonValue
---@param right JsonValue
---@param defaults? JsonValue
---@param root? boolean
---@return boolean
local function same_values(left, right, defaults, root)
    if left == right then return true end
    if type(left) ~= "table" or type(right) ~= "table" then return false end
    local fallback = object(defaults) or {}
    ---@param key string|integer
    local function matches(key)
        if root and key == "schema" then return true end
        ---@type JsonValue
        local base = fallback[key]
        return same_values(control_value(key, left[key], base, root),
                             control_value(key, right[key], base, root), base, false)
    end
    for key in pairs(left) do
        if not matches(key) then return false end
    end
    for key in pairs(right) do
        if left[key] == nil and not matches(key) then return false end
    end
    return true
end

---@param document JsonObject
---@param defaults JsonObject
---@return JsonObject
local function playback_buffers(document, defaults)
    if document.schema ~= 2 then return document end
    local fields = object(document.interpolation) or {}
    local legacy = object(document.legacy)
    if not legacy then return fields end
    local controls, settings = object(legacy.controls), object(legacy.settings)
    if controls and settings and same_values(fields, controls, defaults, true) then
        return settings
    end
    return fields
end

---@param value JsonValue
---@return string[]?
local function media_files(value)
    if type(value) ~= "table" then return nil end
    local metadata = getmetatable(value)
    if metadata and metadata.type == "MAP" then return nil end
    local count, length = 0, #value
    if length > maximum_media_files then return nil end
    ---@type string[]
    local files = {}
    for index, path in pairs(value) do
        if type(index) ~= "number" or index < 1 or index > length then return nil end
        if type(path) ~= "string" or path == "" or path:find("[%z\1-\31]") then return nil end
        files[index] = path
        count = count + 1
    end
    if count ~= length then return nil end
    return files
end

---@param raw string
---@return boolean
local function has_null_or_nul(raw)
    if raw:find("\0", 1, true) then return true end
    if raw:find("\\u0000", 1, true) and raw:gsub("\\\\", ""):find("\\u0000", 1, true) then return true end
    if not raw:find("null", 1, true) then return false end
    local tokens = raw:gsub("\\.", ""):gsub('"[^"]*"', "")
    return tokens:find("null", 1, true) ~= nil
end

---@param path string
---@return QualityHistory
local function load_quality(path)
    ---@module 'player.playback_quality'
    local module = assert(loadfile(path))()
    assert(type(module) == "table" and type(module.new) == "function", "Invalid playback quality module")
    local history = module.new()
    assert(type(history) == "table" and type(history.reset) == "function" and type(history.sample) == "function",
        "Invalid playback quality history")
    return history
end

---@param config PlaybackConfig
---@param viewport_active fun(): boolean
---@return PlaybackSession
local function start_session(config, viewport_active)
    local quality = load_quality(config.quality)
    ---@module 'player.playlist'
    local playlist = assert(loadfile(config.playlist))()
    assert(type(playlist) == "table" and type(playlist.enqueue) == "function" and type(playlist.finish) == "function"
        and type(playlist.count) == "function" and type(playlist.rejected) == "string", "Invalid playlist module")
    local played, failed = false, false
    local awaiting_restart = false
    local attempt, ask_sequence = 0, 0
    ---@type integer?
    local loading_entry
    ---@type {id: string?, entry: integer?}?
    local start_request
    ---@type number?
    local last_drop
    ---@type PlaybackStats?
    local playback
    ---@type {files: string[], id: string}[]
    local pending_asks = {}
    ---@type PlayerDrop[]
    local queued_drops = {}
    ---@type fun(data: PlayerDrop)
    local apply_drop
    ---@type PlaybackPresentation
    local after_start = "quit_app"

    ---@return string?, string?
    local function settings_source()
        local path = config.state .. "/settings.json"
        local info = utils.file_info(path)
        if info and not info.is_file then return nil, "Settings must be a regular file" end
        local file, err, errno = io.open(path, "rb")
        if not file then
            if errno == 2 then return '{"schema":2}', nil end
            return nil, err or "The saved interpolation settings could not be read."
        end
        local raw = read_and_close(file)
        if not raw then return nil, "Settings document is too large or empty" end
        return raw, nil
    end

    ---@return PlaybackSettings?, string?
    local function inspect_settings()
        local raw, err = settings_source()
        if not raw then return nil, err end
        local document = object(utils.parse_json(raw))
        if not document then return nil, "The saved interpolation settings could not be read." end
        if document.schema ~= nil and document.schema ~= 1 and document.schema ~= 2 then
            return nil, "Unsupported settings schema"
        end
        ---@type PlaybackSettings
        local settings = {raw = raw, document = document, after_start = "quit_app", new_files = "append"}
        if document.preferences == nil then return settings, nil end
        local choices = object(document.preferences)
        if document.schema ~= 2 or not choices then return nil, "Unknown preferences settings" end
        local mode, presentation = choices.new_files, choices.after_start
        if mode == "append" or mode == "replace" or mode == "ask" then
            settings.new_files = mode
        elseif mode ~= nil then
            return nil, "Unsupported new-file behavior"
        end
        if presentation == "quit_app" or presentation == "menu_bar" or presentation == "keep_open" then
            settings.after_start = presentation
        elseif presentation ~= nil then
            return nil, "Unsupported after-start behavior"
        end
        for key in pairs(choices) do
            if key ~= "new_files" and key ~= "after_start" then return nil, "Unknown preferences settings" end
        end
        return settings, nil
    end

    ---@param status? "idle"|"started"|"queued"
    ---@return PlaybackSnapshot
    local function snapshot(status)
        ---@type PlaybackSnapshot
        local result = {
            ok = true, status = status or (playback and "started" or "idle"),
            after_start = after_start, playback = playback,
        }
        local pending = pending_asks[1]
        if pending then result.status, result.files, result.ask_id = "ask", pending.files, pending.id end
        return result
    end

    local function publish()
        mp.set_property_native(property .. "status", snapshot())
    end

    ---@param id string?
    ---@param value PlaybackSnapshot|PlaybackError
    local function reply(id, value)
        if id then mp.set_property_native(property .. "reply", {id = id, result = value}) end
    end

    ---@param id string?
    ---@param message string
    local function reject_files(id, message)
        if id then
            reply(id, {ok = false, status = "error", message = message})
        else
            mp.commandv("show-text", message)
        end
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

    ---@param message string
    local function fail(message)
        if failed then return end
        failed, playback = true, nil
        local graph = report()
        local detail = graph.message
        if type(detail) == "string" then message = detail end
        ---@type PlaybackError
        local failure = {
            ok = false, status = "error", message = message,
            failure_id = config.identity .. "-" .. attempt, after_start = after_start,
            file_title = video_title(mp.get_property("path")), rate_error = graph.rate_error == true,
        }
        local temporary = config.state .. "/.error-" .. config.identity
        local raw = utils.format_json(failure)
        if raw then
            if write_document(temporary, raw) then
                failure.recorded = os.rename(temporary, config.state .. "/event-" .. config.identity .. ".json") == true
            end
            os.remove(temporary)
        end
        mp.set_property_native(property .. "status", failure)
        if start_request then reply(start_request.id, failure) end
        notify_launcher()
        mp.commandv("quit", 2)
    end

    ---@param filters PlayerFilter[]?
    local function filter_active(filters)
        if type(filters) ~= "table" then return false end
        for _, filter in ipairs(filters) do
            if type(filter) ~= "table" then return false end
            if filter.label == "svp-interpolate" and filter.name == "vapoursynth" and filter.enabled ~= false then return true end
        end
        return false
    end

    ---@return PlayerFilter[]?
    local function other_filters()
        local configured = mp.get_property_native("vf", {})
        if type(configured) ~= "table" then return nil end
        ---@type PlayerFilter[]
        local filters = {}
        for _, filter in ipairs(configured) do
            if type(filter) ~= "table" then return nil end
            if filter.label ~= "svp-input" and filter.label ~= "svp-interpolate" then filters[#filters + 1] = filter end
        end
        return filters
    end

    local function configure_file()
        os.remove(config.runtime .. "/graph-" .. attempt .. ".json")
        attempt = attempt + 1
        playback = nil
        quality:reset()
        local settings, err = inspect_settings()
        if not settings then fail(assert(err)); return end
        after_start = settings.after_start
        local buffers = playback_buffers(settings.document, config.defaults)
        local payload = utils.format_json({
            schema = 2, plugins = config.plugins, document = settings.raw, attempt = attempt,
        })
        local filters = other_filters()
        if not payload or not filters then fail("The interpolation filter could not start."); return end
        ---@type table<string, string>
        local params = {file = config.graph, ["user-data"] = payload}
        for _, option in ipairs(buffer_options) do
            local field = buffers[option.key]
            local value = type(field) == "string" and tonumber(field) or finite(field)
            if value and value >= 1 and value <= option.maximum and value % 1 == 0 then
                params[option.parameter] = tostring(value)
            end
        end
        filters[#filters + 1] = {label = "svp-input", name = "lavfi", enabled = true, params = {graph = config.normalizer}}
        filters[#filters + 1] = {label = "svp-interpolate", name = "vapoursynth", enabled = true, params = params}
        if not mp.set_property_native("vf", filters) then fail("The interpolation filter could not start."); return end
        mp.set_property_native("hr-seek-framedrop", false)
        publish()
    end

    local function publish_metadata()
        if not playback then return end
        local title = video_title(mp.get_property("media-title"))
        playback.title = title ~= "" and title or video_title(mp.get_property("path"))
        local refresh = finite(mp.get_property_number("display-fps"))
        local filtered = finite(mp.get_property_number("estimated-vf-fps"))
        playback.display_limited = refresh and refresh > 0 and filtered
            and filtered * mp.get_property_number("speed", 1) > refresh * 1.02 or false
        publish()
    end

    ---@param target number
    local function sample_target(target)
        local drop = mp.get_property("options/framedrop", "no")
        local paused = mp.get_property_bool("pause", false)
        ---@type QualitySample
        local values = {
            paused = paused,
            seeking = awaiting_restart or mp.get_property_bool("seeking", false) or mp.get_property_bool("paused-for-cache", false),
            avsync = finite(mp.get_property_number("avsync")),
            decoder_drops = finite(mp.get_property_number("decoder-frame-drop-count")),
        }
        if drop:find("vo", 1, true) then values.output_drops = finite(mp.get_property_number("frame-drop-count")) end
        if mp.get_property_bool("display-sync-active", false) then values.display_delays = finite(mp.get_property_number("vo-delayed-frame-count")) end
        ---@class PlaybackStats: QualityResult
        ---@field title string
        ---@field interpolation boolean
        ---@field target_fps number
        ---@field paused boolean
        ---@field display_limited boolean
        local current = quality:sample(values, mp.get_time())
        current.interpolation, current.target_fps, current.paused = true, target, paused
        playback = current
        publish_metadata()
    end

    local function sample()
        if playback then sample_target(playback.target_fps) end
    end

    local function opened()
        if failed or viewport_active() then return end
        if not filter_active(mp.get_property_native("vf")) then fail("The interpolation filter failed or was disabled"); return end
        local target = finite(report().target_fps)
        if not target or target <= 0 or type(mp.get_property_native("video-out-params")) ~= "table" then
            fail("The selected source did not produce an interpolated video frame.")
            return
        end
        played = true
        if not playback or awaiting_restart or playback.target_fps ~= target then
            awaiting_restart = false
            quality:reset()
            sample_target(target)
        else
            publish_metadata()
        end
        if start_request and (start_request.entry == nil or start_request.entry == loading_entry) then
            local problem = playlist.finish()
            if problem then reject_files(start_request.id, problem)
            else reply(start_request.id, snapshot("started")) end
            start_request = nil
        end
        while not failed and not start_request and #queued_drops > 0 do
            apply_drop(table.remove(queued_drops, 1))
        end
    end

    ---@param idle boolean?
    local function quit_if_idle(idle)
        if idle and played and not failed and not start_request and #pending_asks == 0 then mp.commandv("quit") end
    end

    ---@param files string[]
    ---@param action PlaybackAction
    ---@param id? string
    ---@param ask_id? string
    local function open_files(files, action, id, ask_id)
        local pending = pending_asks[1]
        if ask_id and pending and pending.id == ask_id then
            files = pending.files
        elseif ask_id or action == "cancel" or pending and action ~= "auto" and same_values(pending.files, files) then
            if ask_id then
                local problem = playlist.finish(ask_id)
                if problem then reject_files(id, problem); return end
            end
            local result = snapshot()
            result.stale_ask = true
            reply(id, result)
            return
        end
        if action == "cancel" then
            table.remove(pending_asks, 1)
            publish()
            reply(id, snapshot(playback and "queued" or "idle"))
            quit_if_idle(mp.get_property_bool("idle-active", false))
            return
        end
        if failed then return end
        if #files == 0 then reply(id, {ok = false, status = "error", message = "Choose at least one movie"}); return end
        local settings, reason = inspect_settings()
        if not settings then
            reject_files(id, assert(reason))
            return
        end
        after_start = settings.after_start
        local selected = action == "auto" and settings.new_files or action
        local count = selected == "ask" and playlist.count()
        if selected == "ask" and not count then reject_files(id, playlist.rejected); return end
        if count and count > 0 then
            ask_sequence = ask_sequence + 1
            pending_asks[#pending_asks + 1] = {files = files, id = config.identity .. "-" .. ask_sequence}
            publish()
            reply(id, snapshot())
            if not id and not pending then notify_launcher() end
            return
        end
        local resume = ask_id ~= nil and mp.get_property_bool("idle-active", false)
        local entry, starts, err = playlist.enqueue(files, selected == "replace", resume, ask_id)
        if not entry then
            reject_files(id, assert(err))
            return
        end
        if ask_id then table.remove(pending_asks, 1) end
        if starts then
            start_request = {id = id, entry = entry}
        else
            reply(id, snapshot("queued"))
        end
        publish()
    end

    ---@param data PlayerDrop
    apply_drop = function(data)
        local extensions = mp.get_property_native("options/sub-auto-exts", {})
        ---@type table<string, boolean>
        local subtitles = {}
        if type(extensions) == "string" then
            for ext in extensions:gmatch("[^,]+") do subtitles[string.lower(ext)] = true end
        elseif type(extensions) == "table" then
            for _, ext in ipairs(extensions) do
                if type(ext) == "string" then subtitles[string.lower(ext)] = true end
            end
        end
        ---@type string[]
        local videos = {}
        for _, path in ipairs(data.files) do
            local ext = path:match("%.([^./]+)$") or ""
            if subtitles[ext:lower()] then
                mp.commandv("sub-add", path, "select")
            else
                local info = utils.file_info(path)
                if path == "" or path:find("%c") or not info or not info.is_file then
                    reject_files(nil, "A readable local movie file is required: " .. video_title(path))
                    return
                end
                videos[#videos + 1] = path
            end
        end
        if #videos > 0 then open_files(videos, "auto") end
    end

    ---@param data PlayerDrop?
    local function dropped(_, data)
        if type(data) ~= "table" or not finite(data.time) or data.time == last_drop then return end
        if type(data.files) ~= "table" or #data.files == 0 then return end
        for _, path in ipairs(data.files) do
            if type(path) ~= "string" then return end
        end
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
        if type(raw) ~= "string" then return end
        local request = object(utils.parse_json(raw))
        if not request or has_null_or_nul(raw) then return end
        local id, action = request.id, request.action
        if type(id) ~= "string" or id == "" then return end
        local ask_id = request.ask_id
        if ask_id ~= nil then
            if type(ask_id) ~= "string" or ask_id == "" or action == "auto" then return end
        end
        local files = media_files(request.files)
        if not files then return end
        if action == "auto" or action == "append" or action == "replace" or action == "cancel" then
            open_files(files, action, id, ask_id)
        end
    end)
    mp.add_hook("on_load", 50, configure_file)
    mp.register_event("start-file", function(event) loading_entry = event.playlist_entry_id end)
    mp.register_event("playback-restart", opened)
    mp.register_event("seek", function()
        awaiting_restart = true
        sample()
    end)
    mp.register_event("end-file", function(event)
        if event.reason == "error" then
            fail("mpv could not decode or process the selected movie")
        elseif event.reason == "eof" and not playback then
            fail("The selected source did not produce an interpolated video frame.")
        end
        playback = nil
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
        if playback and not viewport_active() and not filter_active(filters) then fail("The interpolation filter failed or was disabled") end
    end)
    mp.observe_property("dropped-files", "native", dropped)
    mp.observe_property("pause", "bool", sample)
    mp.enable_messages("error")
    mp.register_event("log-message", function(event)
        if type(event.prefix) == "string" and event.prefix:find("vapoursynth", 1, true) then
            fail("The interpolation filter could not process this video.")
        end
    end)
    mp.add_periodic_timer(2, sample)
    mp.add_timeout(20, function()
        if not played and not start_request and not failed then mp.commandv("quit", 2) end
    end)
    publish()
    mp.set_property(property .. "identity", config.identity)
    return {fail = fail}
end

return start_session
