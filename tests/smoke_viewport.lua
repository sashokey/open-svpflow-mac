local host = require "mp"

---@param compat string
---@param fields string
---@param reason string
local function reject_session(compat, fields, reason)
    local document = '{"identity":"test","runtime":"local","state":"state","quality":"quality.lua","playlist":"playlist.lua",'
        .. '"plugins":"plugins","graph":"graph.vpy","normalizer":"scale",' .. fields .. '}'
    ---@param name string
    local function getenv(name)
        if name == "OPEN_SVPFLOW_SESSION" then return document end
        return os.getenv(name)
    end
    local function load_invalid_module()
        return function() return false end
    end
    local script = assert(loadfile(compat))
    local environment = {os = {getenv = getenv}, loadfile = load_invalid_module}
    setfenv(script, setmetatable(environment, {__index = _G}))
    local accepted, failure = pcall(script)
    assert(not accepted and type(failure) == "string" and failure:find(reason, 1, true),
        "Expected rejection for " .. fields .. ", got " .. tostring(failure))
end

local function verify()
    local compat = assert(os.getenv("OPEN_SVPFLOW_TEST_COMPAT"))
    ---@type table<string, fun()>, table<string, fun()>, table<string, fun()>
    local events, hooks, observers = {}, {}, {}
    local timer = {active = false}
    ---@type fun()?
    local timeout
    function timer:kill() self.active = false end
    function timer:resume() self.active = true end
    function timer:fire()
        assert(self.active, "Resize was not scheduled")
        self.active = false
        assert(timeout)()
    end

    local input = {name = "lavfi", label = "svp-input", params = {graph = "scale=w=iw:h=ih,format=pix_fmts=yuv420p|yuv444p"}}
    local source_graph = input.params.graph
    ---@type PlayerFilter
    local output = {label = "svp-interpolate", name = "vapoursynth"}
    local user_filter = {name = "scale", label = "user-filter", enabled = false}
    ---@type PlayerFilter[]
    local filters = {input, output, user_filter}
    ---@type PlayerTrack[]
    local tracks = {{type = "video", id = 1, ["demux-w"] = 3840, ["demux-h"] = 2160}}
    ---@type table<string, PlayerGeometry|{w: number, h: number, ml: string, mr: number, mt: number, mb: number}>
    local geometry = {["video-dec-params"] = {w = 3840, h = 2160}}
    ---@type table<string, boolean>
    local properties = {seekable = true}
    ---@type table<string, string>
    local strings = {platform = "darwin"}
    ---@type table<string, number>
    local numbers = {}
    local updates = 0

    local function unexpected()
        error("Unexpected player interaction in viewport test")
    end
    package.loaded.mp = {
        commandv = unexpected,
        command_native = unexpected,
        command_native_async = unexpected,
        register_script_message = unexpected,
        add_periodic_timer = unexpected,
        get_time = unexpected,
        enable_messages = unexpected,
        msg = {info = unexpected},
        ---@param name string
        ---@param default? string
        get_property = function(name, default) return strings[name] or default end,
        ---@param name string
        ---@param default? boolean
        get_property_bool = function(name, default)
            if properties[name] == nil then return default end
            return properties[name]
        end,
        ---@param name string
        ---@param default? PlayerGeometry
        get_property_native = function(name, default)
            if name == "vf" then return filters end
            if name == "track-list" then return tracks end
            return geometry[name] or default
        end,
        ---@param name string
        ---@param default? number
        get_property_number = function(name, default) return numbers[name] or default end,
        ---@param name string
        ---@param value string
        set_property = function(name, value)
            strings[name] = value
            return true
        end,
        ---@param name string
        ---@param value boolean|PlayerFilter[]
        set_property_native = function(name, value)
            if name == "vf" then
                assert(type(value) == "table")
                assert(properties["file-local-options/auto-window-resize"] == false or input.params.graph == source_graph)
                assert(value[2] == output and value[3] == user_filter, "Other filters changed")
                updates = updates + 1
                filters = value
            else
                assert(type(value) == "boolean")
                properties[name] = value
            end
            return true
        end,
        ---@param name string
        ---@param _ integer
        ---@param callback fun()
        add_hook = function(name, _, callback) hooks[name] = callback end,
        ---@param name string
        ---@param callback fun()
        register_event = function(name, callback) events[name] = callback end,
        ---@param name string
        ---@param _ string
        ---@param callback fun()
        observe_property = function(name, _, callback) observers[name] = callback end,
        ---@param _ number
        ---@param callback fun()
        ---@param disabled? boolean
        add_timeout = function(_, callback, disabled)
            timer.active, timeout = not disabled, callback
            return timer
        end,
    }
    dofile(compat)
    assert(observers["video-target-params/w"], "Rendered video width is not tracked")
    assert(observers["video-target-params/h"], "Rendered video height is not tracked")
    hooks.on_preloaded()
    assert(output.enabled == false, "Interpolation started before the viewport was known")
    assert(properties.pause == true, "Playback advanced while probing the viewport")
    geometry["video-target-params"] = {w = 3840, h = 2160}
    geometry["osd-dimensions"] = {w = 3840, h = 2160}
    events["playback-restart"]()
    assert(output.enabled == false, "Probe frame enabled interpolation before viewport sampling")
    geometry["video-target-params"] = {w = 2528, h = 1422}
    geometry["osd-dimensions"] = {w = 2528, h = 1600}
    observers["osd-dimensions"]()
    timer:fire()
    assert(output.enabled == true, "Interpolation was not enabled after the viewport was measured")
    assert(input.params.graph:find("min(2528,1422*iw/ih)", 1, true))
    assert(input.params.graph:find("min(1422,2528*ih/iw)", 1, true))
    assert(properties.pause == true, "Playback resumed before a filtered frame")
    local startup_updates = updates
    events["playback-restart"]()
    assert(properties.pause == false, "Playback did not resume after the first filtered frame")
    events["video-reconfig"]()
    assert(updates == startup_updates, "First filtered frame caused another filter update")
    geometry["video-target-params"] = {w = 1700, h = 956}
    geometry["osd-dimensions"] = {w = 1700, h = 1024}
    observers["video-target-params/w"]()
    geometry["video-target-params"] = {w = 1280, h = 720}
    geometry["osd-dimensions"] = {w = 1280, h = 800}
    observers["video-target-params/h"]()
    assert(updates == startup_updates, "Filter rebuilt during an interactive resize")
    timer:fire()
    assert(updates == startup_updates + 1 and input.params.graph:find("min(1280,720*iw/ih)", 1, true))
    events["video-reconfig"]()
    assert(updates == startup_updates + 1, "Filter rebuilt again during output reconfiguration")
    geometry["video-target-params"] = {w = 1280, h = 719}
    observers["video-target-params/h"]()
    timer:fire()
    assert(updates == startup_updates + 1, "A rounding change fed back into an unchanged viewport")
    geometry["osd-dimensions"] = {w = 2048, h = 1400, ml = 64, mr = 64, mt = 160, mb = 160}
    observers["osd-dimensions"]()
    timer:fire()
    assert(input.params.graph:find("min(1920,1080*iw/ih)", 1, true), "A stale renderer size overrode the current video rectangle")
    assert(input.params.graph:find("min(1080,1920*ih/iw)", 1, true))
    geometry["video-out-params"] = {dw = 2449, dh = 1378, rotate = 0}
    numbers["current-window-scale"] = 1
    geometry["osd-dimensions"] = {w = 2449, h = 1378, ml = 0, mr = 0, mt = 0, mb = 0, par = 1}
    observers["osd-dimensions"]()
    timer:fire()
    assert(input.params.graph:find("min(2449,1378*iw/ih)", 1, true))
    local confirmed_updates = updates
    geometry["osd-dimensions"] = {w = 2505, h = 1409, ml = 0, mr = 0, mt = 0, mb = 0, par = 1}
    observers["osd-dimensions"]()
    timer:fire()
    assert(updates == confirmed_updates, "A proposed output size rebuilt interpolation while the actual window stayed unchanged")
    timer:fire()
    assert(updates == confirmed_updates, "Retrying an unconfirmed size rebuilt interpolation")
    properties["options/hidpi-window-scale"] = true
    numbers["display-hidpi-scale"] = 2
    numbers["current-window-scale"] = 0.5111
    timer:fire()
    assert(updates == confirmed_updates + 1 and input.params.graph:find("min(2505,1409*iw/ih)", 1, true),
        "A confirmed Retina window resize did not update interpolation")
    geometry["video-out-params"] = {dw = 20000, dh = 1378, rotate = 0}
    numbers["current-window-scale"] = 0.30714
    geometry["osd-dimensions"] = {w = 2612, h = 1469, ml = 0, mr = 0, mt = 0, mb = 0, par = 1}
    observers["osd-dimensions"]()
    timer:fire()
    assert(updates == confirmed_updates + 2 and input.params.graph:find("min(2612,1469*iw/ih)", 1, true),
        "A real resize was rejected for a display width beyond mpv's scale limit")
    numbers["current-window-scale"] = nil
    user_filter.enabled = true
    events["video-reconfig"]()
    assert(input.params.graph == source_graph, "A downstream filter received unexpectedly scaled input")
    user_filter.enabled = false
    strings["options/video-unscaled"] = "downscale-big"
    geometry["video-target-params"] = {w = 1920, h = 1080}
    geometry["osd-dimensions"] = {w = 2400, h = 1350}
    observers["osd-dimensions"]()
    timer:fire()
    assert(input.params.graph:find("min(2400,1350*iw/ih)", 1, true), "An unscaled renderer could not regain resolution")
    strings["options/video-unscaled"] = "no"
    geometry["video-target-params"] = {w = 5120, h = 2880}
    geometry["osd-dimensions"] = {w = 5120, h = 2880}
    observers["video-target-params/w"]()
    timer:fire()
    assert(input.params.graph == source_graph, "Larger viewport upscaled the source")
    observers["video-target-params/h"]()
    local unchanged = updates
    geometry["video-dec-params"] = nil
    events["video-reconfig"]()
    assert(updates == unchanged, "A reconfiguration without video changed the filters")
    events["end-file"]()
    assert(not timer.active, "Resize survived end of file")

    properties.seekable = false
    hooks.on_preloaded()
    assert(output.enabled == true and properties.pause == false, "A non-seekable source entered the viewport probe")
    events["end-file"]()
    properties.seekable = true
    properties["partially-seekable"] = true
    hooks.on_preloaded()
    assert(output.enabled == true and properties.pause == false, "A partially seekable stream entered the viewport probe")
    events["end-file"]()

    properties["partially-seekable"] = false
    numbers["options/frames"] = 1
    hooks.on_preloaded()
    assert(output.enabled == true and properties.pause == false, "A viewport probe used a frame from a limited run")
    events["end-file"]()
    numbers["options/frames"] = -1
    hooks.on_preloaded()
    events["playback-restart"]()
    events["end-file"]()
    assert(properties.pause == false and not timer.active, "An interrupted probe kept the player paused")
    properties.seekable = false
    hooks.on_preloaded()
    assert(output.enabled == true, "An interrupted probe disabled interpolation for the next file")
    events["end-file"]()
    output.enabled = false
    properties.seekable = true
    hooks.on_preloaded()
    assert(output.enabled == false and properties.pause == false, "Startup enabled an intentionally disabled filter")

    events["end-file"]()
    geometry["video-dec-params"] = {w = 3840, h = 2160}
    geometry["video-target-params"] = {w = 1280, h = 720}
    geometry["osd-dimensions"] = {w = 1400, h = 800, ml = "10", mr = 0, mt = 0, mb = 0}
    events["playback-restart"]()
    timer:fire()
    assert(input.params.graph:find("min(1280,720*iw/ih)", 1, true), "Text margins changed the renderer size")
    reject_session(compat, '"module":false,"defaults":{}', "Invalid playback session")
    reject_session(compat, '"module":"invalid.lua","defaults":5', "Invalid playback session")
    reject_session(compat, '"module":"invalid.lua","defaults":[]', "Invalid playback session")
    reject_session(compat, '"module":"invalid.lua","defaults":{}', "Invalid playback module")
end

local ok, error_message = pcall(verify)
if ok then
    print("PASS: viewport geometry and resize handling")
else
    print(error_message)
end
host.commandv("quit", ok and 0 or 1)
