local mp = require "mp"
local json = require "mp.utils"

local function read(path)
    local file = io.open(path, "r")
    if not file then return nil end
    local data = file:read("*a")
    file:close()
    return data
end

mp.register_event("playback-restart", function()
    local directory = os.getenv("OPEN_SVPFLOW_GRAPH_DIR")
    if not directory then return end
    local attempt = tonumber(read(directory .. "/cli-attempt"))
    if not attempt then return end
    local data = read(directory .. "/graph-" .. attempt .. ".json")
    local report = data and json.parse_json(data)
    if report and report.target_fps then
        print("OSVP_TARGET_FPS=" .. report.target_fps)
    end
end)
