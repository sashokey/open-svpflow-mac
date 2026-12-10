local utils = require "mp.utils"
local function read_options()
    mp.unregister_idle(read_options)
    local options = {
        save = mp.get_property_native("options/save-position-on-quit", false),
        resume = mp.get_property_native("options/resume-playback", true),
        directory = mp.get_property("current-watch-later-dir"),
        options = mp.get_property_native("options/watch-later-options"),
        check_mtime = mp.get_property_native("options/resume-playback-check-mtime", false),
        ignore_path = mp.get_property_native("options/ignore-path-in-watch-later-config", false),
        write_filename = mp.get_property_native("options/write-filename-in-watch-later-config", false),
    }
    io.stdout:write(utils.format_json(options) .. "\n")
    io.stdout:flush()
    mp.commandv("quit")
end
mp.register_idle(read_options)
