local utils = require "mp.utils"
local track_report = os.getenv("OPEN_SVPFLOW_STREAM_TRACKS")

local requested_subtitle = os.getenv("OPEN_SVPFLOW_SUBTITLE")
if requested_subtitle and requested_subtitle ~= "" then
    mp.add_hook("on_preloaded", 50, function()
        for _, track in ipairs(mp.get_property_native("track-list", {})) do
            if track.type == "sub" and track["external-filename"] == requested_subtitle then
                mp.set_property_number("sid", track.id)
                return
            end
        end
    end)
end

local function capture_tracks()
    local properties = {}
    for _, name in ipairs({"options/start", "options/aid", "options/sid", "duration", "media-title"}) do
        properties[name] = mp.get_property_native(name)
    end
    local tracks = {}
    for _, track in ipairs(mp.get_property_native("track-list", {})) do
        if track.type == "audio" or track.type == "sub" then
            local item = {}
            for _, name in ipairs({"type", "id", "selected", "title", "lang", "external-filename"}) do
                item[name] = track[name]
            end
            tracks[#tracks + 1] = item
        end
    end
    properties["track-list"] = tracks
    local encoded = utils.format_json(properties)
    if not encoded then return end
    local temporary = track_report .. ".tmp"
    local file = io.open(temporary, "wb")
    if not file then return end
    local written = file:write(encoded)
    if file:close() and written then os.rename(temporary, track_report) end
end

if track_report then mp.add_hook("on_loaded", 50, capture_tracks) end

mp.enable_messages("error")
mp.register_event("log-message", function(event)
    if event.prefix:find("vapoursynth", 1, true) then
        mp.commandv("quit", 2)
    end
end)
