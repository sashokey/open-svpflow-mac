---@alias JsonValue boolean|number|string|JsonObject|JsonValue[]|nil
---@alias JsonObject table<string, JsonValue>

---@class (exact) PlayerUtils
---@field file_info fun(path: string): {is_file: boolean, is_dir: boolean, size: integer}?
---@field parse_json fun(data: string): JsonValue, string?
---@field format_json fun(value: table): string?, string?
local utils = {}
return utils
