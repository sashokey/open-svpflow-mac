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
    if type(report) ~= "table" then return end
    ---@type JsonValue
    local rate = report.target_fps
    if type(rate) == "number" and rate > 0 and rate < math.huge then
        print("OSVP_TARGET_FPS=" .. rate)
    end
end)
