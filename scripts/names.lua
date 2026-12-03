--- The names RailBow gives presets ("Default", "Preset <n>", "<name> - copy")
--- come from the locale (railbow-preset-name). A preset gets the English name at
--- once (scripts/presets.lua makes it), and the player's translation when the
--- game sends it (on_string_translated), unless it was renamed meanwhile.
---
--- storage.railbow_translations: by request id, {player_index, preset, fallback}
--- (the preset itself, so moving or deleting presets meanwhile doesn't matter).
local refresh = require("scripts.gui.refresh")

local names = {}

--- @param player LuaPlayer
--- @param preset RailBowPreset
--- @param localised LocalisedString
function names.translate(player, preset, localised)
    if not (preset and player.connected) then return end
    local id = player.request_translation(localised)
    if not id then return end
    storage.railbow_translations = storage.railbow_translations or {}
    storage.railbow_translations[id] = { player_index = player.index, preset = preset, fallback = preset.name }
end

--- @param e EventData.on_string_translated
local function on_string_translated(e)
    local pending = storage.railbow_translations and storage.railbow_translations[e.id]
    if not pending then return end
    storage.railbow_translations[e.id] = nil
    if not e.translated or pending.preset.name ~= pending.fallback then return end
    pending.preset.name = e.result
    local player = game.get_player(pending.player_index)
    if player then refresh(player) end
end

names.events = {
    [defines.events.on_string_translated] = on_string_translated,
}

return names
