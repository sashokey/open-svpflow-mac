local player = require "mp"
local utils = require "mp.utils"

---@class (exact) PlaybackProbe : PlaybackConfig
---@field module string
---@field first string
---@field second string
---@field subtitle string

---@param value JsonValue
---@param message string
---@return JsonObject
local function require_object(value, message)
    assert(type(value) == "table", message)
    local metadata = getmetatable(value)
    assert(metadata and metadata.type == "MAP", message)
    return value
end

---@return PlaybackProbe
local function read_config()
    local raw = assert(os.getenv("OPEN_SVPFLOW_TEST_PLAYBACK"))
    local document = require_object(utils.parse_json(raw), "Invalid playback configuration")
    local defaults = require_object(document.defaults, "Invalid playback field defaults")
    ---@param name string
    local function text(name)
        local value = document[name]
        assert(type(value) == "string" and value ~= "", "Invalid playback field " .. name)
        return value
    end
    return {
        state = text("state"), runtime = text("runtime"), identity = text("identity"),
        playlist = text("playlist"),
        quality = text("quality"), module = text("module"), graph = text("graph"),
        plugins = text("plugins"), normalizer = text("normalizer"), defaults = defaults,
        first = text("first"), second = text("second"), subtitle = text("subtitle"),
    }
end

---@param config PlaybackProbe
local function exercise_quality(config)
    ---@module 'player.playback_quality'
    local module = assert(loadfile(config.quality))()
    assert(type(module) == "table" and type(module.new) == "function")
    local quality = module.new()
    assert(quality:sample({output_drops = 0}, 0).quality == "checking")
    assert(quality:sample({output_drops = 3}, 2).quality == "checking")
    local attention = quality:sample({output_drops = 6, avsync = 0.008}, 4)
    assert(attention.quality == "attention" and attention.output_drops == 6 and attention.av_offset_ms == 8)
    for now = 6, 40, 2 do quality:sample({output_drops = 6}, now) end
    local recent = quality:sample({output_drops = 6}, 42)
    assert(recent.quality == "excellent" and recent.window_seconds == 30)
    assert(quality:sample({paused = true, output_drops = 6}, 44).output_drops == nil)
    assert(quality:sample({output_drops = 0}, 46).quality == "checking")
    assert(quality:sample({}, 48).output_drops == nil)

    quality:reset()
    quality:sample({output_drops = 0, decoder_drops = 7}, 0)
    quality:sample({output_drops = 3, decoder_drops = 11}, 2)
    quality:sample({output_drops = 6, decoder_drops = 25}, 4)
    local missing = quality:sample({output_drops = 6}, 5)
    assert(missing.output_drops == 6 and missing.decoder_drops == nil and missing.quality == "attention",
        "Losing the decoder counter erased real output drops")
    local returned = quality:sample({output_drops = 6, decoder_drops = 90}, 7)
    assert(returned.output_drops == 6 and returned.decoder_drops == nil and returned.window_seconds == 7)
    local stable = quality:sample({output_drops = 6, decoder_drops = 93}, 11)
    assert(stable.output_drops == 6 and stable.decoder_drops == 3)
    assert(stable.window_seconds == 0, "A shorter decoder window was labelled with the output duration")
    local durations = assert(stable.counter_seconds, "Different counter windows need separate durations")
    assert(durations.output_drops == 11 and durations.decoder_drops == 4 and durations.display_delays == nil)
    local reset = quality:sample({output_drops = 6, decoder_drops = 0}, 13)
    assert(reset.output_drops == 6 and reset.decoder_drops == nil and reset.quality == "attention")
    local resumed = quality:sample({output_drops = 6, decoder_drops = 0}, 17)
    assert(resumed.output_drops == 6 and resumed.decoder_drops == 0 and resumed.window_seconds == 0)
    local resumed_durations = assert(resumed.counter_seconds)
    assert(resumed_durations.output_drops == 17 and resumed_durations.decoder_drops == 4)
    for now = 19, 45, 2 do quality:sample({output_drops = 6, decoder_drops = 0}, now) end
    local aligned = quality:sample({output_drops = 6, decoder_drops = 0}, 47)
    assert(aligned.output_drops == 0 and aligned.decoder_drops == 0)
    assert(aligned.window_seconds == 30 and aligned.counter_seconds == nil,
        "Equal windows did not recover their shared duration")

    quality:reset()
    quality:sample({output_drops = 0, decoder_drops = 7}, 0)
    local shared = quality:sample({output_drops = 6, decoder_drops = 25, display_delays = 3}, 4)
    assert(shared.output_drops == 6 and shared.decoder_drops == 18 and shared.display_delays == nil)
    assert(shared.window_seconds == 4 and shared.counter_seconds == nil)
    local mixed = quality:sample({output_drops = 6, decoder_drops = 25, display_delays = 5}, 8)
    assert(mixed.output_drops == 6 and mixed.decoder_drops == 18 and mixed.display_delays == 2)
    local intervals = assert(mixed.counter_seconds)
    assert(mixed.window_seconds == 0 and intervals.output_drops == 8 and intervals.decoder_drops == 8)
    assert(intervals.display_delays == 4)

    quality:reset()
    quality:sample({output_drops = 0, decoder_drops = 0, display_delays = 0}, 0)
    quality:sample({output_drops = 6, decoder_drops = 3, display_delays = 3}, 2)
    local simultaneous = quality:sample({output_drops = 6, decoder_drops = 3, display_delays = 3}, 4)
    assert(simultaneous.quality == "good")
    local independent = quality:sample({output_drops = 0, decoder_drops = 6}, 6)
    assert(independent.decoder_drops == 6 and independent.output_drops == nil and independent.display_delays == nil)
    assert(independent.quality == "attention")

    quality:reset()
    quality:sample({output_drops = 0, decoder_drops = 10}, 0)
    quality:sample({output_drops = 6, decoder_drops = 10}, 2)
    quality:sample({output_drops = 6, decoder_drops = 20}, 4)
    local discontinuity = quality:sample({output_drops = 6, decoder_drops = 1}, 6)
    assert(discontinuity.output_drops == 6 and discontinuity.decoder_drops == nil and discontinuity.quality == "good")
end

---@alias QueueProbeStatus PlaybackSnapshot|PlaybackError
---@alias QueueProbeReply {id:string, result:QueueProbeStatus}
---@alias QueueProbeValue string|number|boolean|PlayerGeometry|string[]|PlayerFilter[]|QueueProbeStatus|QueueProbeReply

---@class (exact) QueueProbeProperties
---@field ["video-out-params"] PlayerGeometry
---@field ["options/sub-auto-exts"] string[]
---@field ["playlist-count"] integer
---@field ["playlist-pos"]? integer
---@field ["playlist-playing-pos"]? integer
---@field ["options/framedrop"]? string
---@field ["frame-drop-count"]? integer
---@field ["decoder-frame-drop-count"]? integer
---@field ["display-fps"]? number
---@field ["estimated-vf-fps"]? number
---@field speed? number
---@field ["media-title"]? string
---@field ["hr-seek-framedrop"]? boolean
---@field ["user-data/open-svpflow/identity"]? string
---@field ["user-data/open-svpflow/status"]? QueueProbeStatus
---@field ["user-data/open-svpflow/reply"]? QueueProbeReply
---@field path? string
---@field vf? PlayerFilter[]

---@alias QueueProbeEvent fun(event?:PlayerEvent)
---@alias QueueProbeFlag fun(name:string, value:boolean)
---@alias QueueProbeDrop fun(name:string, value:PlayerDrop)
---@alias QueueProbeFilters fun(name:string, value:PlayerFilter[])

---@class (exact) QueueProbeObservers
---@field ["idle-active"]? QueueProbeFlag
---@field ["dropped-files"]? QueueProbeDrop
---@field pause? QueueProbeFlag
---@field vf? QueueProbeFilters

---@class (exact) QueueProbe
---@field properties QueueProbeProperties
---@field events table<string, QueueProbeEvent>
---@field hooks table<string, fun()>
---@field observers QueueProbeObservers
---@field messages table<string, fun(payload:string)>
---@field commands (string|number)[][]
---@field entries {id:integer, path:string}[]
---@field reject? string
---@field reject_remove? boolean
---@field reject_play? boolean
---@field reorder? boolean
---@field omit_id? string
---@field unknown_count? boolean
---@field sample? fun()
---@field clock number

---@param config PlaybackProbe
local function start_queue(config)
    ---@type QueueProbe
    local probe = {
        properties = {["video-out-params"] = {w = 320}, ["options/sub-auto-exts"] = {"srt"}, ["playlist-count"] = 0},
        events = {}, hooks = {}, observers = {}, messages = {}, commands = {}, entries = {}, clock = 0,
    }
    local properties, commands = probe.properties, probe.commands
    local fake = {}

    ---@param name string
    ---@param fallback? QueueProbeValue
    ---@return QueueProbeValue?
    function fake.get_property(name, fallback)
        if name == "playlist-count" and probe.unknown_count then
            probe.unknown_count = false
            return fallback
        end
        local position = tonumber(name:match("^playlist/(%d+)/id$"))
        if position then
            local entry = probe.entries[position + 1]
            return entry and entry.id or fallback
        end
        local value = properties[name]
        if value == nil then return fallback end
        return value
    end
    fake.get_property_native = fake.get_property
    fake.get_property_number = fake.get_property
    fake.get_property_bool = fake.get_property
    ---@param name string
    ---@param value string|boolean|PlayerFilter[]|QueueProbeStatus|QueueProbeReply
    function fake.set_property(name, value) properties[name] = value; return true end
    fake.set_property_native = fake.set_property
    ---@param name string
    ---@param handler QueueProbeEvent
    function fake.register_event(name, handler) probe.events[name] = handler end
    ---@param name string
    ---@param handler fun(payload:string)
    function fake.register_script_message(name, handler) probe.messages[name] = handler end
    ---@param name string
    ---@param _ integer
    ---@param handler fun()
    function fake.add_hook(name, _, handler) probe.hooks[name] = handler end
    ---@param name string
    ---@param _ string
    ---@param handler QueueProbeFlag|QueueProbeDrop|QueueProbeFilters
    function fake.observe_property(name, _, handler) probe.observers[name] = handler end
    function fake.enable_messages() end
    ---@param _ number
    ---@param callback fun()
    function fake.add_periodic_timer(_, callback) probe.sample = callback end
    function fake.add_timeout() end
    function fake.get_time() return probe.clock end
    ---@param name string
    ---@param ... string|number
    function fake.commandv(name, ...)
        commands[#commands + 1] = {name, ...}
        local path, mode = ...
        if name == "loadfile" then
            if type(path) ~= "string" or path == probe.reject then
                if probe.reorder then
                    probe.entries[1], probe.entries[2] = probe.entries[2], probe.entries[1]
                    properties["playlist-pos"] = 1
                end
                return nil, "rejected"
            end
            if mode == "replace" then probe.entries = {} end
            probe.entries[#probe.entries + 1] = {id = #commands, path = path}
            properties["playlist-count"] = #probe.entries
            if mode == "replace" or mode == "append+play" then
                properties.path = path
                properties["playlist-pos"] = #probe.entries - 1
            end
        elseif name == "playlist-remove" then
            if probe.reject_remove then return nil, "remove failed" end
            local index = math.floor(assert(tonumber(path)))
            assert(index == path)
            table.remove(probe.entries, index + 1)
            properties["playlist-count"] = #probe.entries
            local current = properties["playlist-pos"]
            if current and current > index then properties["playlist-pos"] = current - 1 end
            local playing = properties["playlist-playing-pos"]
            if playing and playing > index then properties["playlist-playing-pos"] = playing - 1 end
        elseif name == "playlist-play-index" then
            if probe.reject_play then return nil, "play failed" end
            local index = math.floor(assert(tonumber(path)))
            assert(index == path)
            properties["playlist-pos"] = index
            properties.path = probe.entries[index + 1].path
        end
        return true, nil
    end
    ---@param command string[]
    function fake.command_native(command)
        local ok, err = fake.commandv(unpack(command))
        if not ok then return nil, err end
        if command[2] == probe.omit_id then return {} end
        return {playlist_entry_id = #commands}
    end

    package.loaded.mp = fake
    ---@module 'player.playback'
    local session = assert(loadfile(config.module))()
    assert(type(session) == "function")
    session(config, function() return false end)
    package.loaded.mp = player
    return probe
end

---@param probe QueueProbe
local function reject_malformed_requests(probe)
    local send = assert(probe.messages["open-svpflow-open"])
    for _, payload in ipairs({
        '{"id":"bad-action","action":"unsupported","files":["movie"]}',
        '{"id":"bad-file","action":"append","files":["movie",42]}',
        '{"id":"null-file","action":"replace","files":["movie",null]}',
    }) do
        send(payload)
        assert(#probe.commands == 0, "Malformed request changed the queue: " .. payload)
        assert(probe.properties["user-data/open-svpflow/reply"] == nil, "Malformed request received a reply: " .. payload)
    end
end

---@param config PlaybackProbe
local function exercise_queue(config)
    local probe = start_queue(config)
    reject_malformed_requests(probe)
    local properties, commands = probe.properties, probe.commands
    local events, hooks = probe.events, probe.hooks
    local idle = assert(probe.observers["idle-active"])
    local dropped = assert(probe.observers["dropped-files"])
    local function status() return assert(properties["user-data/open-svpflow/status"]) end
    local function reply() return assert(properties["user-data/open-svpflow/reply"]) end
    local function playback() return assert(status().playback) end
    local function pending_file() return assert(status().files)[1] end
    ---@param time number
    ---@param path string
    local function drop(time, path)
        dropped("dropped-files", {time = time, files = {path}})
    end
    local sample = assert(probe.sample, "Missing periodic playback sample")
    local send = assert(probe.messages["open-svpflow-open"])
    ---@param request {id:string, action:PlaybackAction, files:string[], ask_id?:string}
    local function open(request)
        local payload = assert(utils.format_json(request))
        send(payload)
    end
    open({id = "initial", action = "replace", files = {config.first}})
    assert(properties["user-data/open-svpflow/reply"] == nil)
    drop(1, config.second)
    assert(#commands == 1, "A drop replaced the loading movie before its startup reply")
    events["start-file"]({playlist_entry_id = 1})
    hooks.on_load()
    local report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":48}')
    report:close()
    events["playback-restart"]()
    assert(reply().id == "initial")
    assert(playback().target_fps == 48)
    assert(commands[2][1] == "loadfile" and commands[2][3] == "append")

    local title = string.rep("a", 511)
    properties["media-title"] = title .. "ü"
    sample()
    assert(playback().title == title, "Media title was cut inside a UTF-8 character")
    properties["options/framedrop"] = "vo"
    properties["frame-drop-count"] = 0
    sample()
    properties["frame-drop-count"], probe.clock = 6, 4
    sample()
    assert(playback().output_drops == 6)
    assert(playback().decoder_drops == nil, "An unavailable decoder counter must stay absent")
    properties["decoder-frame-drop-count"] = 7
    sample()
    properties["decoder-frame-drop-count"], probe.clock = 11, 6
    sample()
    properties["decoder-frame-drop-count"], probe.clock = 25, 8
    sample()
    assert(playback().decoder_drops == 18 and playback().output_drops == 6,
        "Output-only framedrop hid reported decoder losses")
    assert(playback().quality == "attention")
    for now = 10, 40, 2 do probe.clock = now; sample() end
    assert(playback().decoder_drops == 0 and playback().quality == "excellent")
    properties["decoder-frame-drop-count"], probe.clock = nil, 42
    sample()
    assert(playback().decoder_drops == nil and playback().output_drops == 0 and playback().quality == "excellent")
    properties["frame-drop-count"], probe.clock = 9, 44
    sample()
    properties["frame-drop-count"], probe.clock = 12, 46
    sample()
    assert(playback().decoder_drops == nil and playback().output_drops == 6 and playback().quality == "attention")
    properties["options/framedrop"], properties["decoder-frame-drop-count"] = "no", 0
    for now = 48, 52, 2 do probe.clock = now; sample() end
    assert(playback().decoder_drops == 0 and playback().output_drops == nil)
    properties["options/framedrop"] = "vo"
    for now = 54, 58, 2 do probe.clock = now; sample() end
    assert(playback().output_drops == 0 and playback().decoder_drops == 0)
    events.seek()
    assert(playback().output_drops == nil, "Seeking exposed old quality data")
    report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":72}')
    report:close()
    events["playback-restart"]()
    assert(playback().target_fps == 72, "Graph restart retained an old target rate")

    drop(2, config.subtitle)
    assert(commands[#commands][1] == "sub-add")
    assert(commands[#commands][2] == config.subtitle)
    local next_settings = assert(io.open(config.state .. "/settings.json", "w"))
    next_settings:write('{"schema":2,"preferences":{"new_files":"invalid"}}')
    next_settings:close()
    local before = #commands
    open({id = "invalid", action = "auto", files = {config.second}})
    assert(reply().result.ok == false and #commands == before, "An invalid policy changed the queue")

    next_settings = assert(io.open(config.state .. "/settings.json", "w"))
    next_settings:write('{"schema":2,"preferences":{"new_files":"ask"}}')
    next_settings:close()
    drop(3, config.second)
    assert(status().status == "ask" and pending_file() == config.second)
    assert(#commands == before)
    local first_ask = status().ask_id
    drop(3.5, config.first)
    assert(pending_file() == config.second, "A later drop replaced the question on screen")
    assert(first_ask and status().ask_id == first_ask)
    idle("idle-active", true)
    assert(#commands == before, "The player quit with unanswered questions")
    open({id = "missing cancel", action = "cancel", files = {}})
    assert(reply().id == "missing cancel" and reply().result.stale_ask == true and status().ask_id == first_ask
        and #commands == before, "A cancellation without an ID consumed the current question")
    open({id = "missing append", action = "append", files = {config.second}})
    assert(reply().id == "missing append" and reply().result.stale_ask == true and status().ask_id == first_ask
        and #commands == before, "A matching path answered the question without an append ID")
    open({id = "missing replace", action = "replace", files = {config.second}})
    assert(reply().id == "missing replace" and reply().result.stale_ask == true and status().ask_id == first_ask
        and #commands == before, "A matching path answered the question without a replace ID")
    open({id = "stale", action = "cancel", files = {}, ask_id = "old-question"})
    assert(reply().result.ask_id == first_ask and #commands == before, "A stale answer modified the queue")
    assert(reply().result.stale_ask == true, "A stale answer may trigger launcher effects")
    open({id = "cancel", action = "cancel", files = {}, ask_id = first_ask})
    local second_ask = reply().result.ask_id
    assert(second_ask and second_ask ~= first_ask and pending_file() == config.first)
    assert(#commands == before)
    open({id = "append", action = "append", files = {}, ask_id = second_ask})
    assert(reply().result.status == "queued" and status().files == nil)
    assert(#commands == before + 1 and commands[#commands][2] == config.first)
    before = #commands
    drop(3.75, config.first)
    local repeated = assert(status().ask_id)
    assert(repeated ~= second_ask and pending_file() == config.first)
    open({id = "old append", action = "append", files = {}, ask_id = second_ask})
    assert(reply().result.stale_ask == true and reply().result.ask_id == repeated and #commands == before)
    open({id = "current cancel", action = "cancel", files = {}, ask_id = repeated})
    assert(status().ask_id == nil and #commands == before)
    events["end-file"]({reason = "eof"})
    assert(status().status == "idle" and status().playback == nil)

    drop(4, config.first)
    assert(status().status == "ask", "A drop replaced the playlist while its next entry was loading")
    assert(#commands == before)

    next_settings = assert(io.open(config.state .. "/settings.json", "w"))
    next_settings:write('{"schema":2,"interpolation":{"buffered_frames":"17"},"legacy":{"controls":{"buffered_frames":17},"settings":{"buffered_frames":5,"concurrent_frames":3}}}')
    next_settings:close()
    hooks.on_load()
    local filters = assert(properties.vf)
    local params = assert(filters[#filters].params)
    assert(params["buffered-frames"] == "5" and params["concurrent-frames"] == "3", "Legacy buffer values disagree with the graph")

    ---@param controls string
    local function selected_buffer(controls)
        local settings = assert(io.open(config.state .. "/settings.json", "w"))
        settings:write('{"schema":2,"interpolation":{"buffered_frames":17,"native":{"super":{}}},'
            .. '"legacy":{"controls":' .. controls .. ',"settings":{"buffered_frames":5}}}')
        settings:close()
        hooks.on_load()
        local current = assert(properties.vf)
        return assert(current[#current].params)["buffered-frames"]
    end
    assert(selected_buffer('{"buffered_frames":"17","fi_mode":4}') == "5")
    assert(selected_buffer('{"buffered_frames":"17","native":{"super":{"pel":2}}}') == "17")

    local marker = assert(utils.format_json({identity = config.identity}))
    for _, name in ipairs({"owner.json", "session.json"}) do
        local file = assert(io.open(config.runtime .. "/" .. name, "w"))
        file:write(marker)
        file:close()
    end
    events.shutdown()
    for _, name in ipairs({"owner.json", "session.json"}) do
        assert(utils.file_info(config.runtime .. "/" .. name), "Cleanup discarded ownership before removing the runtime")
    end
end

---@param config PlaybackProbe
local function exercise_batch(config)
    local probe = start_queue(config)
    local send = assert(probe.messages["open-svpflow-open"])
    local properties = probe.properties
    local function submit(id, action, files, ask_id)
        send(assert(utils.format_json({id = id, action = action, files = files, ask_id = ask_id})))
    end
    local function rejected(id)
        local reply = assert(properties["user-data/open-svpflow/reply"])
        assert(reply.id == id and not reply.result.ok and reply.result.status == "error",
            "Rejected batch was acknowledged as queued or started")
    end
    submit("seed", "replace", {config.first})
    local original = probe.entries[1].id
    probe.reject = config.second
    submit("partial", "append", {config.first, config.second, config.first})
    rejected("partial")
    assert(#probe.entries == 1 and probe.entries[1].id == original, "Partial append changed the original queue")
    assert(probe.commands[4][1] == "playlist-remove" and #probe.commands == 4, "Attempted an unaccepted suffix")
    submit("replacement", "replace", {config.first, config.second})
    rejected("replacement")
    assert(#probe.entries == 1 and probe.entries[1].id == original, "Partial replacement lost the playing file")
    probe.reject = nil
    submit("retry", "append", {config.first, config.second, config.first})
    local reply = assert(properties["user-data/open-svpflow/reply"])
    assert(reply.id == "retry" and reply.result.status == "queued")
    assert(#probe.entries == 4 and probe.entries[1].id == original)
    assert(probe.entries[2].path == config.first and probe.entries[3].path == config.second
        and probe.entries[4].path == config.first, "Retry duplicated or reordered files")
    probe.reject_play = true
    submit("start-failed", "replace", {config.second, config.first})
    rejected("start-failed")
    assert(#probe.entries == 4 and probe.entries[1].id == original)
end

---@param config PlaybackProbe
local function exercise_drop_errors(config)
    for _, scenario in ipairs({"rejected", "invalid", "rollback", "reordered"}) do
        local probe = start_queue(config)
        local properties = probe.properties
        properties["playlist-count"] = 1
        properties["playlist-pos"] = 0
        properties.path = config.first
        probe.entries[1] = {id = 42, path = config.first}
        probe.reject = config.second
        probe.reject_remove = scenario == "rollback"
        probe.reorder = scenario == "reordered"
        local dropped = assert(probe.observers["dropped-files"])
        local target = scenario == "invalid" and config.runtime .. "/absent.mkv" or config.second
        dropped("dropped-files", {time = 1, files = {config.first, target}})
        local last = assert(probe.commands[#probe.commands])
        assert(last[1] == "show-text" and type(last[2]) == "string" and last[2] ~= "",
            "Dropped batch did not report a nonfatal error: " .. scenario)
        for _, command in ipairs(probe.commands) do
            assert(command[1] ~= "quit" and command[1] ~= "playlist-play-index")
            if scenario == "reordered" then assert(command[1] ~= "playlist-remove") end
        end
        local playing = assert(properties["playlist-pos"])
        assert(probe.entries[playing + 1].id == 42 and properties.path == config.first)
        if scenario == "rejected" or scenario == "invalid" then
            assert(#probe.entries == 1, "Dropped batch left a duplicate")
        else
            assert(#probe.entries == 2, "An unsuccessful rollback silently discarded an entry")
            probe.reject = nil
            probe.reject_remove = false
            probe.reorder = false
            dropped("dropped-files", {time = 2, files = {config.first, target}})
            assert(#probe.entries == 3 and probe.entries[1].id == 42
                and probe.entries[2].path == config.first and probe.entries[3].path == target,
                "A retry after interrupted rollback duplicated a staged file")
        end
    end
end

---@param config PlaybackProbe
local function exercise_interrupted_cleanup(config)
    local probe = start_queue(config)
    local properties = probe.properties
    local send = assert(probe.messages["open-svpflow-open"])
    local function submit(id, action, files, status)
        send(assert(utils.format_json({id = id, action = action, files = files})))
        local reply = assert(properties["user-data/open-svpflow/reply"])
        assert(reply.id == id and reply.result.status == status and reply.result.ok == (status ~= "error"),
            "Unexpected response for " .. id)
    end
    properties["playlist-count"] = 1
    properties["playlist-pos"] = 0
    properties.path = config.first
    probe.entries[1] = {id = 42, path = config.first}
    local batch = {config.first, config.second}
    probe.unknown_count = true
    submit("unknown playlist", "append", {config.second}, "error")
    assert(#probe.entries == 1 and probe.entries[1].id == 42 and #probe.commands == 0,
        "A missing playlist count must not turn append into replace")
    probe.reject = config.second
    probe.reject_remove = true
    submit("first failure", "append", batch, "error")
    local staged = probe.entries[2].id
    submit("other batch", "append", {config.first, config.first, config.second}, "error")
    assert(#probe.entries == 2 and probe.entries[2].id == staged, "A new batch displaced unfinished cleanup")
    probe.reject_remove = false
    probe.reject = nil
    probe.unknown_count = true
    submit("unknown cleanup state", "append", batch, "error")
    assert(#probe.entries == 2 and probe.entries[2].id == staged, "Missing count silently discarded cleanup")
    properties["playlist-pos"] = 1
    submit("playing", "append", batch, "error")
    assert(#probe.entries == 2 and probe.entries[2].id == staged, "Cleanup removed the currently playing item")
    properties["playlist-pos"] = 0
    properties["playlist-playing-pos"] = 1
    submit("still playing", "append", batch, "error")
    assert(#probe.entries == 2 and probe.entries[2].id == staged, "Cleanup removed a playing file during a switch")
    properties["playlist-playing-pos"] = 0
    submit("clean retry", "append", batch, "queued")
    assert(#probe.entries == 3 and probe.entries[1].id == 42 and probe.entries[2].id ~= staged)
    probe.reject_remove = true
    send(assert(utils.format_json({id = "late failure", action = "replace", files = {config.second, config.first}})))
    local playing = assert(properties["playlist-pos"])
    local active_id = probe.entries[playing + 1].id
    assert(playing == 3 and properties.path == config.second)
    assert(probe.commands[#probe.commands][1] == "playlist-play-index", "Cleaned up the old playlist before playback started")
    assert(assert(properties["user-data/open-svpflow/reply"]).id == "clean retry")
    properties["playlist-playing-pos"] = playing
    probe.events["start-file"]({playlist_entry_id = active_id})
    probe.hooks.on_load()
    local report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":48}')
    report:close()
    probe.events["playback-restart"]()
    local failure = assert(properties["user-data/open-svpflow/reply"])
    assert(failure.id == "late failure" and not failure.result.ok and failure.result.status == "error")
    submit("blocked", "append", batch, "error")
    assert(#probe.entries == 5 and probe.entries[playing + 1].id == active_id)
    probe.reject_remove = false
    submit("after cleanup", "append", {config.first}, "queued")
    assert(#probe.entries == 3 and probe.entries[1].id == active_id and properties["playlist-pos"] == 0,
        "Replacement cleanup removed a new file or kept old records")
end

---@param config PlaybackProbe
local function exercise_answer_cleanup(config)
    local settings = assert(io.open(config.state .. "/settings.json", "w"))
    settings:write('{"schema":2,"preferences":{"new_files":"ask"}}')
    settings:close()
    local probe = start_queue(config)
    local properties = probe.properties
    local send = assert(probe.messages["open-svpflow-open"])
    local function result() return assert(properties["user-data/open-svpflow/reply"]).result end
    properties["playlist-count"] = 1
    properties["playlist-pos"] = 0
    properties["playlist-playing-pos"] = 0
    probe.entries[1] = {id = 42, path = config.first}
    probe.unknown_count = true
    send(assert(utils.format_json({id = "missing count", action = "auto", files = {config.first}})))
    assert(not result().ok and #probe.commands == 0, "A missing playlist count bypassed the question")
    send(assert(utils.format_json({id = "offer", action = "auto", files = {config.first, config.second}})))
    local question = result()
    assert(question.ok and question.status == "ask")
    local key = assert(question.ask_id)
    local function answer(id)
        send(assert(utils.format_json({id = id, action = "replace", files = {}, ask_id = key})))
    end
    probe.reject_remove = true
    answer("accepted")
    local first, second = probe.entries[2].id, probe.entries[3].id
    properties["playlist-playing-pos"] = 1
    probe.events["start-file"]({playlist_entry_id = first})
    probe.hooks.on_load()
    local report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":48}')
    report:close()
    probe.events["playback-restart"]()
    assert(not result().ok and #probe.entries == 3)
    answer("blocked retry")
    assert(not result().ok and #probe.entries == 3, "An accepted answer hid unfinished cleanup")
    probe.reject_remove = false
    local before = #probe.commands
    send(assert(utils.format_json({id = "foreign", action = "replace", files = {}, ask_id = "unrelated"})))
    assert(#probe.commands == before and #probe.entries == 3, "A foreign answer changed the playlist")
    answer("complete retry")
    assert(result().ok and #probe.entries == 2 and probe.entries[1].id == first and probe.entries[2].id == second,
        "Retry must finish cleanup without loading the same files again")
    answer("stale retry")
    assert(#probe.entries == 2 and probe.entries[1].id == first and probe.entries[2].id == second)
    assert(os.remove(config.state .. "/settings.json"))
end

---@param config PlaybackProbe
local function exercise_missing_id(config)
    for _, files in ipairs({{config.first, config.second}, {config.second}}) do
        local probe = start_queue(config)
        local properties = probe.properties
        local send = assert(probe.messages["open-svpflow-open"])
        properties["playlist-count"] = 1
        properties["playlist-pos"] = 0
        probe.entries[1] = {id = 42, path = config.first}
        probe.omit_id = config.second
        local function submit(id)
            send(assert(utils.format_json({id = id, action = "append", files = files})))
            local reply = assert(properties["user-data/open-svpflow/reply"])
            assert(reply.id == id and not reply.result.ok, "Accepted an unidentifiable playlist edit")
        end
        submit("missing")
        probe.omit_id = nil
        submit("retry")
        assert(#probe.entries == 2 and probe.entries[1].id == 42 and probe.entries[2].path == config.second,
            "An ambiguous load duplicated a file or removed a foreign entry")
    end
end

---@param config PlaybackProbe
local function exercise_sample_boundaries(config)
    local probe = start_queue(config)
    local properties, events = probe.properties, probe.events
    local sample = assert(probe.sample)
    local function restart()
        properties["user-data/open-svpflow/status"] = nil
        events["playback-restart"]()
        assert(properties["user-data/open-svpflow/status"], "A restart did not publish the playback status")
    end
    local function playback()
        local status = assert(properties["user-data/open-svpflow/status"])
        return assert(status.playback)
    end
    properties["options/framedrop"] = "vo"
    properties["frame-drop-count"], properties["decoder-frame-drop-count"] = 0, 7
    properties["media-title"] = "First"
    properties["display-fps"], properties["estimated-vf-fps"], properties.speed = 60, 48, 1
    probe.hooks.on_load()
    local report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":48}')
    report:close()
    restart()
    probe.clock = 2
    sample()
    properties["frame-drop-count"], properties["decoder-frame-drop-count"], probe.clock = 3, 10, 3
    restart()
    properties["frame-drop-count"], properties["decoder-frame-drop-count"], probe.clock = 6, 13, 4
    sample()
    assert(playback().output_drops == 6 and playback().decoder_drops == 6)
    assert(playback().quality == "good", "An extra restart split one sampling interval")
    assert(playback().title == "First" and not playback().display_limited)
    properties["frame-drop-count"], properties["decoder-frame-drop-count"] = 12, 19
    properties["media-title"], probe.clock = "Second", 4.25
    restart()
    assert(playback().title == "Second", "A restart left the previous media title visible")
    properties["display-fps"], probe.clock = 30, 4.5
    restart()
    assert(playback().display_limited, "A new display refresh rate was ignored")
    properties.speed, probe.clock = 0.5, 4.75
    restart()
    assert(not playback().display_limited, "A new playback speed was ignored")
    properties["estimated-vf-fps"], probe.clock = 72, 5
    restart()
    assert(playback().display_limited)
    assert(playback().output_drops == 6 and playback().decoder_drops == 6 and playback().quality == "good")
    assert(playback().window_seconds == 4, "An unchanged restart displaced the last timed sample")

    events.seek()
    for now = 6, 10, 2 do
        probe.clock = now
        properties["frame-drop-count"], properties["decoder-frame-drop-count"] = now * 8, now * 9
        sample()
        assert(playback().quality == "checking" and playback().output_drops == nil and playback().decoder_drops == nil,
            "The sampler counted a seek before playback resumed")
    end
    events.seek()
    properties["frame-drop-count"], properties["decoder-frame-drop-count"], probe.clock = 96, 100, 11
    restart()
    properties["frame-drop-count"], properties["decoder-frame-drop-count"], probe.clock = 98, 105, 13
    sample()
    assert(playback().quality == "checking")
    properties["frame-drop-count"], properties["decoder-frame-drop-count"], probe.clock = 102, 109, 15
    sample()
    assert(playback().quality == "attention" and playback().window_seconds == 4)
    assert(playback().output_drops == 6 and playback().decoder_drops == 9, "Seek losses leaked into playback")
    report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":72}')
    report:close()
    restart()
    assert(playback().target_fps == 72, "Graph restart retained an old target rate")
    assert(playback().quality == "checking" and playback().window_seconds == 0)
    assert(os.remove(config.runtime .. "/graph-1.json"))
end

local ok, failure = pcall(function()
    local config = read_config()
    exercise_quality(config)
    exercise_sample_boundaries(config)
    exercise_drop_errors(config)
    exercise_interrupted_cleanup(config)
    exercise_answer_cleanup(config)
    exercise_missing_id(config)
    exercise_batch(config)
    exercise_queue(config)
    local probe = start_queue(config)
    probe.events["end-file"]({reason = "error"})
    assert(utils.file_info(config.state .. "/event-" .. config.identity .. ".json"), "Missing session-specific failure")
end)
if not ok then
    io.stderr:write(tostring(failure) .. "\n")
    player.commandv("quit", 1)
else
    player.commandv("quit")
end
