local player = require "mp"
local utils = require "mp.utils"
local config = assert(utils.parse_json(os.getenv("OPEN_SVPFLOW_TEST_PLAYBACK")))

local function exercise_quality()
    local quality = assert(loadfile(config.quality))().new()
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

local function exercise_queue()
    local properties = {["video-out-params"] = {w = 320}, ["options/sub-auto-exts"] = {"srt"}, ["playlist-count"] = 0}
    local events, hooks, observers, messages, commands = {}, {}, {}, {}, {}
    local sample, clock = nil, 0
    local fake = {}

    function fake.get_property(name, fallback) return properties[name] or fallback end
    fake.get_property_native = fake.get_property
    fake.get_property_number = fake.get_property
    fake.get_property_bool = fake.get_property
    function fake.set_property(name, value) properties[name] = value; return true end
    fake.set_property_native = fake.set_property
    function fake.register_event(name, handler) events[name] = handler end
    function fake.register_script_message(name, handler) messages[name] = handler end
    function fake.add_hook(name, _, handler) hooks[name] = handler end
    function fake.observe_property(name, _, handler) observers[name] = handler end
    function fake.enable_messages() end
    function fake.add_periodic_timer(_, callback) sample = callback end
    function fake.add_timeout() end
    function fake.get_time() return clock end
    function fake.commandv(...) commands[#commands + 1] = {...}; return true end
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
    local session = assert(loadfile(config.module))()
    session(config, function() return false end)
    package.loaded.mp = player

    local status = "user-data/open-svpflow/status"
    local reply = "user-data/open-svpflow/reply"
    local open = messages["open-svpflow-open"]
    open(utils.format_json({id = "initial", action = "replace", files = {config.first}}))
    assert(properties[reply] == nil)
    observers["dropped-files"](nil, {time = 1, files = {config.second}})
    assert(#commands == 1, "A drop replaced the loading movie before its startup reply")
    events["start-file"]({playlist_entry_id = 1})
    hooks.on_load()
    local report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":48}')
    report:close()
    events["playback-restart"]()
    assert(properties[reply].id == "initial")
    assert(properties[status].playback.target_fps == 48)
    assert(commands[2][1] == "loadfile" and commands[2][3] == "append")

    local title = string.rep("a", 511)
    properties["media-title"] = title .. "ü"
    sample()
    assert(properties[status].playback.title == title, "Media title was cut inside a UTF-8 character")
    properties["options/framedrop"] = "vo"
    properties["frame-drop-count"] = 0
    sample()
    properties["frame-drop-count"], clock = 6, 4
    sample()
    assert(properties[status].playback.output_drops == 6)
    events.seek()
    assert(properties[status].playback.output_drops == nil, "Seeking exposed old quality data")
    report = assert(io.open(config.runtime .. "/graph-1.json", "w"))
    report:write('{"target_fps":72}')
    report:close()
    events["playback-restart"]()
    assert(properties[status].playback.target_fps == 72, "Graph restart retained an old target rate")

    observers["dropped-files"](nil, {time = 2, files = {config.subtitle}})
    assert(commands[#commands][1] == "sub-add")
    assert(commands[#commands][2] == config.subtitle)
    local next_settings = assert(io.open(config.state .. "/settings.json", "w"))
    next_settings:write('{"schema":2,"preferences":{"new_files":"invalid"}}')
    next_settings:close()
    local before = #commands
    open(utils.format_json({id = "invalid", action = "auto", files = {config.second}}))
    assert(properties[reply].result.ok == false and #commands == before, "An invalid policy changed the queue")

    next_settings = assert(io.open(config.state .. "/settings.json", "w"))
    next_settings:write('{"schema":2,"preferences":{"new_files":"ask"}}')
    next_settings:close()
    observers["dropped-files"](nil, {time = 3, files = {config.second}})
    assert(properties[status].status == "ask" and properties[status].files[1] == config.second)
    assert(#commands == before)
    local first_ask = properties[status].ask_id
    observers["dropped-files"](nil, {time = 3.5, files = {config.first}})
    assert(properties[status].files[1] == config.second, "A later drop replaced the question on screen")
    assert(first_ask and properties[status].ask_id == first_ask)
    observers["idle-active"](nil, true)
    assert(#commands == before, "The player quit with unanswered questions")
    open(utils.format_json({id = "stale", action = "cancel", files = {}, ask_id = "old-question"}))
    assert(properties[reply].result.ask_id == first_ask and #commands == before, "A stale answer modified the queue")
    assert(properties[reply].result.stale_ask == true, "A stale answer may trigger launcher effects")
    open(utils.format_json({id = "cancel", action = "cancel", files = {}, ask_id = first_ask}))
    local second_ask = properties[reply].result.ask_id
    assert(second_ask and second_ask ~= first_ask and properties[status].files[1] == config.first)
    assert(#commands == before)
    open(utils.format_json({id = "append", action = "append", files = {}, ask_id = second_ask}))
    assert(properties[reply].result.status == "queued" and properties[status].files == nil)
    assert(#commands == before + 1 and commands[#commands][2] == config.first)
    before = #commands
    events["end-file"]({reason = "eof"})
    assert(properties[status].status == "idle" and properties[status].playback == nil)

    observers["dropped-files"](nil, {time = 4, files = {config.first}})
    assert(properties[status].status == "ask", "A drop replaced the playlist while its next entry was loading")
    assert(#commands == before)

    next_settings = assert(io.open(config.state .. "/settings.json", "w"))
    next_settings:write('{"schema":2,"interpolation":{"buffered_frames":"17"},"legacy":{"controls":{"buffered_frames":17},"settings":{"buffered_frames":5,"concurrent_frames":3}}}')
    next_settings:close()
    hooks.on_load()
    local filter = properties.vf[#properties.vf]
    assert(filter.params["buffered-frames"] == "5" and filter.params["concurrent-frames"] == "3", "Legacy buffer values disagree with the graph")

    for _, name in ipairs({"owner.json", "session.json"}) do
        local file = assert(io.open(config.runtime .. "/" .. name, "w"))
        file:write(utils.format_json({identity = config.identity}))
        file:close()
    end
    events.shutdown()
    for _, name in ipairs({"owner.json", "session.json"}) do
        assert(utils.file_info(config.runtime .. "/" .. name), "Cleanup discarded ownership before removing the runtime")
    end
end

local ok, failure = pcall(function()
    exercise_quality()
    exercise_queue()
end)
if not ok then
    io.stderr:write(tostring(failure) .. "\n")
    player.commandv("quit", 1)
else
    player.commandv("quit")
end
