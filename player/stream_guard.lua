mp.enable_messages("error")
mp.register_event("log-message", function(event)
    if event.prefix:find("vapoursynth", 1, true) then
        mp.commandv("quit", 2)
    end
end)
