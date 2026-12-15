local mp = require "mp"
mp.register_event("playback-restart", function()
    mp.add_timeout(0.05, function() mp.commandv("vf", "remove", "@svp-interpolate") end)
end)
