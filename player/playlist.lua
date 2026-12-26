local mp = require "mp"

local function playlist_count()
    local count = mp.get_property_number("playlist-count")
    if not count or count < 0 or count % 1 ~= 0 then return nil end
    return math.floor(count)
end

---@param first number
---@param entries number[]
local function remove_entries(first, entries)
    for offset = #entries, 1, -1 do
        local index = first + offset - 1
        if mp.get_property_number("playlist/" .. index .. "/id") ~= entries[offset]
            or mp.get_property_number("playlist-pos") == index
            or mp.get_property_number("playlist-playing-pos") == index
            or not mp.commandv("playlist-remove", index) then return false end
    end
    return true
end

---@param entries integer[]
local function retry_removal(entries)
    local count = playlist_count()
    if not count then return false end
    ---@type table<number, boolean>
    local staged = {}
    for _, id in ipairs(entries) do staged[id] = true end
    for index = count - 1, 0, -1 do
        local id = mp.get_property_number("playlist/" .. index .. "/id")
        if not id or staged[id] and not remove_entries(index, {id}) then return false end
    end
    return true
end

local rejected = "mpv could not open the selected movie."
local partial = "mpv could not restore the playlist. Check the queue before retrying."
---@type integer[]?
local pending_removal
---@type number?
local unconfirmed
---@type string?
local replacement_answer

---@param answer? string
---@return string?
local function finish(answer)
    if answer and answer ~= replacement_answer then return nil end
    if pending_removal and not retry_removal(pending_removal) then return partial end
    pending_removal = nil
    if unconfirmed then
        local count = playlist_count()
        if not count then return partial end
        for index = 0, count - 1 do
            local id = mp.get_property_number("playlist/" .. index .. "/id")
            if not id or unconfirmed < 0 or id == unconfirmed then return partial end
        end
        unconfirmed = nil
    end
    replacement_answer = nil
    return nil
end

---@param first number
---@param added integer[]
---@return string
local function rollback(first, added)
    if remove_entries(first, added) then return rejected end
    pending_removal = added
    return partial
end

---@param files string[]
---@param replace boolean
---@param resume boolean
---@param answer? string
---@return integer?, boolean, string?
local function enqueue(files, replace, resume, answer)
    local unfinished = finish()
    if unfinished then return nil, false, unfinished end
    local count = playlist_count()
    if not count then return nil, false, rejected end
    replace = replace or count == 0
    local starts = replace or resume
    if #files == 1 then
        local mode = replace and "replace" or starts and "append+play" or "append"
        local entry, err = mp.command_native({"loadfile", files[1], mode})
        if err then return nil, false, rejected end
        if not entry or not entry.playlist_entry_id then
            unconfirmed = mp.get_property_number("playlist/" .. (replace and 0 or count) .. "/id", -1)
            return nil, false, partial
        end
        return entry.playlist_entry_id, starts, nil
    end
    ---@type integer[]
    local original = {}
    if replace then
        for index = 0, count - 1 do
            local id = mp.get_property_number("playlist/" .. index .. "/id")
            if not id or id % 1 ~= 0 then return nil, false, rejected end
            original[#original + 1] = math.floor(id)
        end
    end
    ---@type integer[]
    local added = {}
    for _, file in ipairs(files) do
        local entry, err = mp.command_native({"loadfile", file, "append"})
        if err then return nil, false, rollback(count, added) end
        if not entry or not entry.playlist_entry_id then
            unconfirmed = mp.get_property_number("playlist/" .. (count + #added) .. "/id", -1)
            rollback(count, added)
            return nil, false, partial
        end
        added[#added + 1] = entry.playlist_entry_id
    end
    if starts then
        if mp.get_property_number("playlist/" .. count .. "/id") ~= added[1]
            or not mp.commandv("playlist-play-index", count) then
            return nil, false, rollback(count, added)
        end
        if #original > 0 then
            pending_removal = original
            replacement_answer = answer
        end
    end
    return added[1], starts, nil
end

return {enqueue = enqueue, finish = finish, count = playlist_count, rejected = rejected}
