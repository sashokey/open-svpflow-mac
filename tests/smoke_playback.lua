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
end

---@alias QueueProbeStatus PlaybackSnapshot|PlaybackError
---@alias QueueProbeReply {id:string, result:QueueProbeStatus}
---@alias QueueProbeValue string|number|boolean|PlayerGeometry|string[]|PlayerFilter[]|QueueProbeStatus|QueueProbeReply

---@class (exact) QueueProbeProperties
---@field ["video-out-params"] PlayerGeometry
---@field ["options/sub-auto-exts"] string[]
---@field ["playlist-count"] integer
---@field ["options/framedrop"]? string
---@field ["frame-drop-count"]? integer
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
---@field sample? fun()
---@field clock number

---@param config PlaybackProbe
local function start_queue(config)
    ---@type QueueProbe
    local probe = {
        properties = {["video-out-params"] = {w = 320}, ["options/sub-auto-exts"] = {"srt"}, ["playlist-count"] = 0},
        events = {}, hooks = {}, observers = {}, messages = {}, commands = {}, clock = 0,
    }
    local properties, commands = probe.properties, probe.commands
    local fake = {}

    ---@param name string
    ---@param fallback? QueueProbeValue
    ---@return QueueProbeValue?
    function fake.get_property(name, fallback)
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
    ---@param ... string|number
    function fake.commandv(...) commands[#commands + 1] = {...}; return true end
    ---@param command string[]
    function fake.command_native(command)
        fake.commandv(unpack(command))
        if command[3] == "replace" then
            properties.path = command[2]
            properties["playlist-count"] = 1
        else
            properties["playlist-count"] = properties["playlist-count"] + 1
        end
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

local ok, failure = pcall(function()
    local config = read_config()
    exercise_quality(config)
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
