local utils = require "mp.utils"

if mp.get_opt("osvp-audio-probe") == "yes" then
    mp.add_hook("on_loaded", 50, function()
        for _, track in ipairs(mp.get_property_native("track-list", {})) do
            if track.type == "audio" and track.selected and not track.external then
                io.stdout:write(tostring(track.id))
                io.stdout:flush()
            end
        end
    end)
    return
end

local track_report = os.getenv("OPEN_SVPFLOW_STREAM_TRACKS")
local source = os.getenv("OPEN_SVPFLOW_STREAM_SOURCE")
local audio_source = os.getenv("OPEN_SVPFLOW_AUDIO_SOURCE")
if source then
    mp.add_hook("on_load", 50, function()
        mp.set_property("stream-open-filename", source)
    end)
end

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

local transport_audio = {aac=true, ac3=true, eac3=true, mp2=true, mp3=true, dts=true}
local copied_track

local function default_audio()
    local probe = mp.command_native({
        name = "subprocess", capture_stdout = true, playback_only = true,
        args = {os.getenv("OPEN_SVPFLOW_MPV"), "--no-config", "--no-terminal", "--no-media-controls",
                "--load-scripts=no", "--macos-app-activation-policy=prohibited", "--force-window=no",
                "--vo=null", "--ao=null", "--frames=0", "--cache=no", "--demuxer=lavf",
                "--demuxer-lavf-probe-info=yes", "--script=" .. os.getenv("OPEN_SVPFLOW_GUARD"),
                "--script-opts=osvp-audio-probe=yes", "--", audio_source}
    })
    if probe and probe.status == 0 then return tonumber(probe.stdout) end
end

local function choose_copy()
    if mp.get_property_number("audio-delay", 0) ~= 0 or mp.get_property_number("speed", 1) ~= 1 then return end
    local tracks = {}
    for _, track in ipairs(mp.get_property_native("track-list", {})) do
        if track.type == "audio" then
            if track.external then return end
            tracks[track.id] = track
        end
    end
    local aid = mp.get_property("aid")
    if aid == "auto" then
        if not next(tracks) then return end
        aid = default_audio()
    end
    local track = tracks[tonumber(aid)]
    if track and transport_audio[track.codec] and track["ff-index"] and track["ff-index"] >= 0
        and mp.set_property("aid", "no") then
        copied_track = track
    end
end

if audio_source then mp.add_hook("on_preloaded", 60, choose_copy) end

local function capture_tracks()
    if source and mp.get_property("file-format") == "mpegts" then
        mp.set_property_number("hr-seek-demuxer-offset", 2)
    end
    local properties = {}
    for _, name in ipairs({"options/start", "options/aid", "options/sid", "duration", "media-title", "demuxer-start-time"}) do
        properties[name] = mp.get_property_native(name)
    end
    local tracks = {}
    for _, track in ipairs(mp.get_property_native("track-list", {})) do
        if track.type == "audio" or track.type == "sub" then
            local item = {}
            for _, name in ipairs({"type", "id", "selected", "title", "lang", "external-filename"}) do
                item[name] = track[name]
            end
            if copied_track and track.type == "audio" and track.id == copied_track.id then
                item.selected = true
                properties["options/aid"] = track.id
                properties.copy_audio = copied_track["ff-index"]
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
