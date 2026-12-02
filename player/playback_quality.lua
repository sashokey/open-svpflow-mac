local window, warmup, sample_gap = 30, 4, 6
local counters = {"output_drops", "decoder_drops", "display_delays"}

local Quality = {}
Quality.__index = Quality

function Quality.new()
    return setmetatable({points = {}}, Quality)
end

function Quality:reset()
    self.points = {}
end

function Quality:sample(values, now)
    local result = {quality = "checking", window_seconds = 0}
    if values.paused or values.seeking then
        self:reset()
        return result
    end
    local points = self.points
    local previous = points[#points]
    if previous then
        local reset = now - previous.time > sample_gap
        for _, name in ipairs(counters) do
            local before, after = previous.values[name], values[name]
            reset = reset or (before == nil) ~= (after == nil) or before and after and after < before
        end
        if reset then self:reset(); points = self.points end
    end
    points[#points + 1] = {time = now, values = values}
    while now - points[1].time > window do table.remove(points, 1) end
    local age = now - points[1].time
    if age < warmup then return result end
    local largest, present, affected = 0, false, 0
    for _, name in ipairs(counters) do
        if values[name] ~= nil then
            present = true
            result[name] = values[name] - points[1].values[name]
            largest = math.max(largest, result[name])
        end
    end
    if not present then return result end
    for index = 2, #points do
        for _, name in ipairs(counters) do
            if values[name] ~= nil and points[index].values[name] > points[index - 1].values[name] then
                affected = affected + 1
                break
            end
        end
    end
    result.quality = affected >= 2 and largest >= 5 and "attention" or affected > 0 and "good" or "excellent"
    result.window_seconds = math.floor(age)
    if values.avsync then result.av_offset_ms = math.floor(values.avsync * 1000 + 0.5) end
    return result
end

return Quality
