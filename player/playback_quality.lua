local window, warmup, sample_gap = 30, 4, 6
---@alias QualityCounter "output_drops"|"decoder_drops"|"display_delays"
---@type QualityCounter[]
local counters = {"output_drops", "decoder_drops", "display_delays"}

---@class QualitySample
---@field paused? boolean
---@field seeking? boolean
---@field avsync? number
---@field output_drops? number
---@field decoder_drops? number
---@field display_delays? number

---@class QualityResult
---@field quality "checking"|"attention"|"good"|"excellent"
---@field window_seconds integer
---@field counter_seconds? table<QualityCounter, integer>
---@field av_offset_ms? integer
---@field output_drops? number
---@field decoder_drops? number
---@field display_delays? number

---@param sample QualitySample
---@param name QualityCounter
---@return number?
local function counter(sample, name)
    if name == "output_drops" then return sample.output_drops end
    if name == "decoder_drops" then return sample.decoder_drops end
    return sample.display_delays
end

---@class QualityHistory
---@field points {time: number, values: QualitySample}[]
local Quality = {}
Quality.__index = Quality

---@return QualityHistory
function Quality.new()
    return setmetatable({points = {}}, Quality)
end

function Quality:reset()
    self.points = {}
end

---@param values QualitySample
---@param now number
---@return QualityResult
function Quality:sample(values, now)
    ---@type QualityResult
    local result = {quality = "checking", window_seconds = 0}
    if values.paused or values.seeking then
        self:reset()
        return result
    end
    local points = self.points
    local previous = points[#points]
    if previous and now - previous.time > sample_gap then
        self:reset()
        points = self.points
    end
    points[#points + 1] = {time = now, values = values}
    while now - points[1].time > window do table.remove(points, 1) end
    ---@type table<QualityCounter, integer>
    local starts = {}
    ---@type table<QualityCounter, integer>
    local durations = {}
    local shortest = window
    local largest, age, affected = 0, 0, 0
    for _, name in ipairs(counters) do
        local current = counter(values, name)
        if current then
            local start, first = #points, current
            while start > 1 do
                local prior = counter(points[start - 1].values, name)
                if not prior or prior > first then break end
                start, first = start - 1, prior
            end
            local duration = math.floor(now - points[start].time)
            if duration >= warmup then
                starts[name] = start
                durations[name] = duration
                shortest = math.min(shortest, duration)
                local delta = current - first
                result[name] = delta
                largest = math.max(largest, delta)
                age = math.max(age, duration)
            end
        end
    end
    if age == 0 then return result end
    for index = 2, #points do
        for _, name in ipairs(counters) do
            local start = starts[name]
            if start and index > start then
                local current, prior = counter(points[index].values, name), counter(points[index - 1].values, name)
                if current and prior and current > prior then
                    affected = affected + 1
                    break
                end
            end
        end
    end
    result.quality = affected >= 2 and largest >= 5 and "attention" or affected > 0 and "good" or "excellent"
    if shortest < age then
        result.counter_seconds = durations
    else
        result.window_seconds = math.floor(age)
    end
    if values.avsync then result.av_offset_ms = math.floor(values.avsync * 1000 + 0.5) end
    return result
end

return Quality
