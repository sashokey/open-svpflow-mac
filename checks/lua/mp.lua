---@class PlayerTimer
---@field resume fun(self: PlayerTimer)
---@field kill fun(self: PlayerTimer)

---@class PlayerEvent
---@field prefix? string
---@field reason? string
---@field playlist_entry_id? integer
---@field text? string

---@class PlayerFilter
---@field label? string
---@field name? string
---@field enabled? boolean
---@field params? table<string, string>

---@class PlayerGeometry
---@field w? number
---@field h? number
---@field dw? number
---@field dh? number
---@field par? number
---@field ml? number
---@field mr? number
---@field mt? number
---@field mb? number
---@field rotate? number

---@class PlayerTrack
---@field type string
---@field id integer
---@field ["demux-w"]? integer
---@field ["demux-h"]? integer

---@class LoadResult
---@field playlist_entry_id? integer

---@class PlayerDrop
---@field files string[]
---@field time number

---@class (exact) PlayerAPI
---@field get_property (fun(name: string, default: string): string)|(fun(name: string): string?)
---@field get_property_bool (fun(name: string, default: boolean): boolean)|(fun(name: string): boolean?)
---@field get_property_number (fun(name: string, default: number): number)|(fun(name: string): number?)
---@field get_property_native (fun(name: 'vf', default: table): PlayerFilter[])|(fun(name: 'vf'): PlayerFilter[]?)|(fun(name: 'track-list', default: table): PlayerTrack[])|(fun(name: 'options/sub-auto-exts', default: table): string|string[])|(fun(name: 'video-out-params'|'video-target-params'|'osd-dimensions', default: table): PlayerGeometry)|(fun(name: 'video-out-params'|'video-dec-params'): PlayerGeometry?)
---@field set_property fun(name: string, value: string): boolean?
---@field set_property_native fun(name: string, value: boolean|table): boolean?
---@field commandv fun(command: string, ...: string|number): boolean?, string?
---@field command_native fun(command: string[]): LoadResult?, string?
---@field command_native_async fun(command: {name: string, playback_only: boolean, detach: boolean, args: string[]}, callback: fun())
---@field register_event fun(name: string, callback: fun(event: PlayerEvent))
---@field register_script_message fun(name: string, callback: fun(payload: string))
---@field observe_property (fun(name: 'vf', kind: 'native', callback: fun(name: string, value: PlayerFilter[]?)))|(fun(name: 'dropped-files', kind: 'native', callback: fun(name: string, value: PlayerDrop?)))|(fun(name: string, kind: 'bool', callback: fun(name: string, value: boolean?)))|(fun(name: string, kind: 'string'|'number'|'native', callback: fun()))
---@field add_hook fun(name: string, priority: integer, callback: fun())
---@field add_periodic_timer fun(interval: number, callback: fun(), disabled?: boolean): PlayerTimer
---@field add_timeout fun(interval: number, callback: fun(), disabled?: boolean): PlayerTimer
---@field get_time fun(): number
---@field enable_messages fun(level: string)
---@field msg {info: fun(message: string)}
local mp = {}
return mp
