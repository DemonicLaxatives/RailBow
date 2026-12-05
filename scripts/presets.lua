--- A player's presets (storage.railbow_tools[player_index]) and what can be done
--- with them, apart from the GUI: add, copy, delete, select, move, rename, hide,
--- and the exchange string's contents. The selected preset is both the one the
--- selection tool lays and the one the window shows to edit.
---
--- A preset can be hidden from the configuration window's drop-down (`hidden`,
--- the preset manager's eye), as in Bézierio. The selected preset is never
--- hidden, and at least one preset is always shown: hiding the selected one
--- selects the nearest shown one, the last shown one can't be hidden, and a
--- delete that leaves none shown shows the one it selects. Exchange strings
--- leave `hidden` out (it's about the list), so imports are shown.
---
--- No game access: the unit tests load this. (Factorio's Lua is 5.2: no math.type.)

--- @class RailBowPreset
--- @field name string
--- @field tiles table<integer, string>  # tile name by offset (-10..10, not 0); gaps allowed
--- @field mode string                  # where sides meet: a pattern.MODES ("nearest", "left", "right")
--- @field clear RailBowClear|nil         # what selections clear from the tiles they lay (nil: the defaults, off)
--- @field decoratives RailBowClearDecoratives|nil  # the decoratives they clear from them (nil: the defaults, off)
--- @field hidden true|nil               # hidden from the configuration window's drop-down

--- Trees, rocks and cliffs a preset's selections clear (presets.clears): when
--- on, those of the kinds ticked; of those, on a blacklist all but the listed
--- ones, on a whitelist only the listed ones. Defaults (no clear): off, every
--- kind ticked, an empty blacklist (so turned on, it clears everything).
--- @class RailBowClear
--- @field on boolean
--- @field trees boolean
--- @field rocks boolean
--- @field cliffs boolean
--- @field list "whitelist"|"blacklist"
--- @field entities string[]              # the entities toggled in the filters window (trees, rocks, cliffs)

--- @class RailBowSelectionTool
--- @field presets RailBowPreset[]
--- @field selected_preset integer       # the one the selection tool lays (and the window shows)
--- @field copied_tile string|nil        # shift + right click on a tile picker copies it
--- @field opened_preset nil             # up to 1.2.x: the preset open in the window; repair drops it
--- @field cover_tiles string[]|nil      # the settings window's cover items, in order (nil: none)
--- @field instant_build boolean|nil     # the settings window's Instant build (development only; nil: on)

local builtin = require("scripts.builtin_presets")
local pattern = require("scripts.pattern")

local presets = {}

local valid_mode = pattern.valid_mode

--- The null tile (prototypes/null-tile.lua): picked for an offset, the floor
--- there is taken away instead of a tile laid.
presets.NULL_TILE = "railbow-null-tile"

presets.MIN_OFFSET = -10
presets.MAX_OFFSET = 10

--- Clearing: the kinds (RailBowClear's toggles) and the lists.
presets.CLEAR_KINDS = { "trees", "rocks", "cliffs" }
presets.CLEAR_LISTS = { "blacklist", "whitelist" }

--- The names RailBow gives presets, in English: the game translates them
--- afterwards (scripts/names.lua, the locale's railbow-preset-name).
presets.DEFAULT_NAME = "Default"
--- @param n integer
--- @return string
function presets.numbered_name(n) return "Preset " .. n end
--- @param name string
--- @return string
function presets.copy_name(name) return name .. " - copy" end

local function copy_tiles(tiles)
    local out = {}
    for d, name in pairs(tiles or {}) do out[d] = name end
    return out
end

--- The clear setting a preset without one has: off, every kind, an empty blacklist.
--- @return RailBowClear
function presets.default_clear()
    return { on = false, trees = true, rocks = true, cliffs = true, list = "blacklist", entities = {} }
end

--- Decoratives a preset's selections clear from the tiles they lay
--- (presets.clears_decorative): when on, on a blacklist all but the listed ones,
--- on a whitelist only the listed ones. Defaults (no setting): off, an empty
--- blacklist (so turned on, it clears every decorative).
--- @class RailBowClearDecoratives
--- @field on boolean
--- @field list string            # a CLEAR_LISTS
--- @field decoratives string[]   # decorative names

--- @return RailBowClearDecoratives
function presets.default_decoratives()
    return { on = false, list = "blacklist", decoratives = {} }
end

--- Names from a list as they should be: strings, once each, and (with `exists`)
--- only those the game has.
--- @param list any
--- @param exists (fun(name: string): boolean)|nil
--- @return string[]
local function valid_names(list, exists)
    local out, seen = {}, {}
    if type(list) ~= "table" then return out end
    for _, name in ipairs(list) do
        if type(name) == "string" and not seen[name] and (not exists or exists(name)) then
            seen[name] = true
            out[#out + 1] = name
        end
    end
    return out
end

--- A decoratives setting as it should be, from anything (a save, an exchange
--- string): what's missing or wrong takes the default; unknown decoratives (and
--- duplicates) are left out. nil when it's all the defaults.
--- @param data any
--- @param decorative_exists (fun(name: string): boolean)|nil  # nil: any name
--- @return RailBowClearDecoratives|nil
function presets.valid_decoratives(data, decorative_exists)
    if type(data) ~= "table" then return nil end
    local out = {
        on = data.on == true,
        list = data.list == "whitelist" and "whitelist" or "blacklist",
        decoratives = valid_names(data.decoratives, decorative_exists),
    }
    if not out.on and out.list == "blacklist" and #out.decoratives == 0 then return nil end
    return out
end

--- Whether a preset's decoratives setting clears a decorative.
--- @param decoratives RailBowClearDecoratives|nil
--- @param name string
--- @return boolean
function presets.clears_decorative(decoratives, name)
    if not (decoratives and decoratives.on) then return false end
    local listed = false
    for _, d in ipairs(decoratives.decoratives) do listed = listed or d == name end
    return listed == (decoratives.list == "whitelist")
end

--- A clear setting as it should be, from anything (a save, an exchange string):
--- what's missing or wrong takes the default; unknown entities (and duplicates)
--- are left out. Nil for the defaults themselves (nothing to keep).
--- @param data any
--- @param entity_exists (fun(name: string): boolean)|nil  # nil: any name
--- @return RailBowClear|nil
function presets.valid_clear(data, entity_exists)
    if type(data) ~= "table" then return nil end
    local out = {
        on = data.on == true,
        trees = data.trees ~= false, rocks = data.rocks ~= false, cliffs = data.cliffs ~= false,
        list = data.list == "whitelist" and "whitelist" or "blacklist",
        entities = valid_names(data.entities, entity_exists),
    }
    if not out.on and out.trees and out.rocks and out.cliffs and out.list == "blacklist" and #out.entities == 0 then return nil end
    return out
end

--- Whether a preset's clear setting clears an entity (see RailBowClear).
--- @param clear RailBowClear|nil
--- @param name string
--- @param kind string|nil  # "trees", "rocks", "cliffs" (nil: none of them, such as a non-rock simple entity)
--- @return boolean
function presets.clears(clear, name, kind)
    if not (clear and clear.on and kind and clear[kind]) then return false end
    local listed = false
    for _, entity in ipairs(clear.entities) do listed = listed or entity == name end
    return listed == (clear.list == "whitelist")
end

--- @param name string
--- @param tiles table<integer, string>|nil
--- @param mode string|nil  # "nearest" unless given
--- @param clear RailBowClear|nil
--- @param decoratives RailBowClearDecoratives|nil
--- @return RailBowPreset
function presets.new(name, tiles, mode, clear, decoratives)
    return { name = name, tiles = tiles or {}, mode = valid_mode(mode), clear = presets.valid_clear(clear),
        decoratives = presets.valid_decoratives(decoratives) }
end

--- Whether new players get the built-in presets (the test mod turns it off).
presets.with_builtin = true

--- A new player's tool: an empty preset, "Default", selected; with `tile_exists`,
--- then the built-in presets (scripts/builtin_presets.lua) whose tiles all exist.
--- @param tile_exists (fun(name: string): boolean)|nil
--- @return RailBowSelectionTool
--- @return string[]  # each preset's name key (railbow-preset-name.<key>)
function presets.new_tool(tile_exists)
    local tool = { presets = { presets.new(presets.DEFAULT_NAME) }, selected_preset = 1, copied_tile = nil }
    local keys = { "default" }
    for _, b in ipairs(tile_exists and builtin or {}) do
        local all = true
        for _, name in pairs(b.tiles) do
            if not tile_exists(name) then all = false end
        end
        if all then
            tool.presets[#tool.presets + 1] = presets.new(b.name, copy_tiles(b.tiles))
            keys[#keys + 1] = b.key
        end
    end
    return tool, keys
end

--- Adds a preset at the end of the list (named "Preset <n>" without a name).
--- @param tool RailBowSelectionTool
--- @param tiles table<integer, string>|nil
--- @param name string|nil
--- @param mode string|nil
--- @param clear RailBowClear|nil
--- @param decoratives RailBowClearDecoratives|nil
--- @return integer  # its index
function presets.add(tool, tiles, name, mode, clear, decoratives)
    local index = #tool.presets + 1
    tool.presets[index] = presets.new(name or presets.numbered_name(index), tiles, mode, clear, decoratives)
    return index
end

--- Adds a copy of a preset at the end of the list, named "<name> - copy".
--- @param tool RailBowSelectionTool
--- @param index integer
--- @return integer|nil  # the copy's index (nil: no such preset)
function presets.copy(tool, index)
    local preset = tool.presets[index]
    if not preset then return nil end
    return presets.add(tool, copy_tiles(preset.tiles), presets.copy_name(preset.name), preset.mode, preset.clear,
        preset.decoratives)
end

--- Deletes a preset, unless it's the last one. The selected preset stays
--- selected (by its new index); when it's the one deleted, the one before it is
--- selected (the first, if it was the first).
--- @param tool RailBowSelectionTool
--- @param index integer
--- @return boolean  # false: it's the last preset (or there's no such preset)
function presets.delete(tool, index)
    local list = tool.presets
    local selected = tool.selected_preset
    if #list <= 1 or not list[index] then return false end
    table.remove(list, index)
    if index < selected then
        tool.selected_preset = selected - 1
    elseif index == selected then
        local start = math.max(1, math.min(index - 1, #list))
        local shown = presets.nearest_visible(list, start)
        if not shown then
            shown = start
            list[shown].hidden = nil
        end
        tool.selected_preset = shown
    end
    return true
end

--- Indices of the shown presets (the configuration window's drop-down), in order.
--- @param tool RailBowSelectionTool
--- @return integer[]
function presets.visible(tool)
    local out = {}
    for i, preset in ipairs(tool.presets) do
        if not preset.hidden then out[#out + 1] = i end
    end
    return out
end

--- The shown preset nearest `index`: itself, else the ones before it, else after.
--- @param list RailBowPreset[]
--- @param index integer
--- @return integer|nil
function presets.nearest_visible(list, index)
    for i = index, 1, -1 do
        if list[i] and not list[i].hidden then return i end
    end
    for i = index + 1, #list do
        if not list[i].hidden then return i end
    end
    return nil
end

--- Whether a preset may be hidden: shown now, and not the last shown one.
--- @param tool RailBowSelectionTool
--- @param index integer
--- @return boolean
function presets.can_hide(tool, index)
    local preset = tool.presets[index]
    return preset ~= nil and not preset.hidden and #presets.visible(tool) > 1
end

--- Hides a preset from the drop-down, or shows it again. Hiding the selected one
--- selects the nearest shown one.
--- @param tool RailBowSelectionTool
--- @param index integer
--- @param hidden boolean
--- @return boolean  # changed
function presets.set_hidden(tool, index, hidden)
    local preset = tool.presets[index]
    if not preset then return false end
    if not hidden then
        if not preset.hidden then return false end
        preset.hidden = nil
        return true
    end
    if not presets.can_hide(tool, index) then return false end
    preset.hidden = true
    if tool.selected_preset == index then
        tool.selected_preset = presets.nearest_visible(tool.presets, index) --[[@as integer]]
    end
    return true
end

--- Swaps a preset's sides: the left of travel's tiles go to the right and back,
--- and "left side first" becomes "right side first" (so it lays as before, for
--- trains going the other way).
--- @param preset RailBowPreset
function presets.swap_sides(preset)
    local swapped = {}
    for d, name in pairs(preset.tiles) do swapped[-d] = name end
    preset.tiles = swapped
    preset.mode = ({ left = "right", right = "left" })[preset.mode] or preset.mode
end

--- Selects a preset (the one the tool lays and the window shows).
--- @param tool RailBowSelectionTool
--- @param index integer
--- @return boolean  # false: no such preset, or it's hidden
function presets.select(tool, index)
    if not tool.presets[index] or tool.presets[index].hidden then return false end
    tool.selected_preset = index
    return true
end

--- Moves a preset up (delta -1) or down (+1) the list; the selection stays on the
--- preset it was on.
--- @param tool RailBowSelectionTool
--- @param index integer
--- @param delta integer
--- @return boolean  # false: no such preset, or nowhere to move it
function presets.move(tool, index, delta)
    local other = index + delta
    local list = tool.presets
    if not list[index] or not list[other] then return false end
    list[index], list[other] = list[other], list[index]
    if tool.selected_preset == index then
        tool.selected_preset = other
    elseif tool.selected_preset == other then
        tool.selected_preset = index
    end
    return true
end

--- Renames a preset; the name is trimmed, and an empty one is refused.
--- @param tool RailBowSelectionTool
--- @param index integer
--- @param name string
--- @return boolean  # false: no such preset, or no name
function presets.rename(tool, index, name)
    local preset = tool.presets[index]
    if not preset or type(name) ~= "string" then return false end
    name = name:match("^%s*(.-)%s*$")
    if name == "" then return false end
    preset.name = name
    return true
end

--- The preset the selection tool lays.
--- @param tool RailBowSelectionTool
--- @return RailBowPreset|nil
function presets.selected(tool)
    return tool.presets[tool.selected_preset]
end

--- Repairs a tool from an older version or a broken save: at least one preset,
--- the selected one existing, every preset with a tiles table. (Up to 1.2.x a
--- tool also had an open preset, opened_preset: gone.)
--- @param tool RailBowSelectionTool
function presets.repair(tool)
    if type(tool.presets) ~= "table" or #tool.presets == 0 then
        tool.presets = { presets.new(presets.DEFAULT_NAME) }
        tool.selected_preset = 1
    end
    for i, preset in ipairs(tool.presets) do
        if type(preset.tiles) ~= "table" then preset.tiles = {} end
        if type(preset.name) ~= "string" then preset.name = presets.numbered_name(i) end
        preset.mode = valid_mode(preset.mode)
        preset.clear = presets.valid_clear(preset.clear)
        preset.decoratives = presets.valid_decoratives(preset.decoratives)
        if preset.hidden ~= true then preset.hidden = nil end
    end
    if not tool.presets[tool.selected_preset] then tool.selected_preset = 1 end
    tool.presets[tool.selected_preset].hidden = nil
    tool.opened_preset = nil
end

--- A preset's tiles that are usable now: tile prototypes that exist (a tile from
--- a mod since removed isn't), at a valid offset.
--- @param tiles table<integer, string>
--- @param tile_exists fun(name: string): boolean
--- @return table<integer, string>
--- @return boolean  # any tile at all
function presets.usable_tiles(tiles, tile_exists)
    local out, any = {}, false
    for d, name in pairs(tiles or {}) do
        if presets.valid_offset(d) and type(name) == "string" and tile_exists(name) then
            out[d] = name
            any = true
        end
    end
    return out, any
end

--- @param d any
--- @return boolean
function presets.valid_offset(d)
    return type(d) == "number" and d == math.floor(d) and d ~= 0 and d >= presets.MIN_OFFSET and d <= presets.MAX_OFFSET
end

--- What an exchange string holds (before JSON and encoding): the preset itself,
--- as 1.2.5 wrote it, so strings shared since then still import (and clear, when
--- it clears something).
--- @param preset RailBowPreset
--- @return table
function presets.to_exchange(preset)
    return { name = preset.name, tiles = copy_tiles(preset.tiles), mode = valid_mode(preset.mode), clear = presets.valid_clear(preset.clear),
        decoratives = presets.valid_decoratives(preset.decoratives) }
end

--- The preset an exchange string holds (after decoding and JSON), or why not.
--- Offsets come back as numbers (JSON makes them strings, or an array's indices);
--- tiles that don't exist here, or at an offset out of range, are left out, and
--- so are entities and decoratives to clear that don't exist here.
--- @param data any
--- @param tile_exists fun(name: string): boolean
--- @param entity_exists (fun(name: string): boolean)|nil  # nil: any name
--- @param decorative_exists (fun(name: string): boolean)|nil  # nil: any name
--- @return RailBowPreset|nil
--- @return string|nil  # the problem: "not-a-table", "missing-fields"
--- @return integer     # tiles left out
function presets.from_exchange(data, tile_exists, entity_exists, decorative_exists)
    if type(data) ~= "table" then return nil, "not-a-table", 0 end
    if type(data.name) ~= "string" or type(data.tiles) ~= "table" then return nil, "missing-fields", 0 end
    local tiles, dropped = {}, 0
    for key, name in pairs(data.tiles) do
        local d = tonumber(key)
        if d and presets.valid_offset(d) and type(name) == "string" and tile_exists(name) then
            tiles[d] = name
        else
            dropped = dropped + 1
        end
    end
    return presets.new(data.name, tiles, data.mode, presets.valid_clear(data.clear, entity_exists),
        presets.valid_decoratives(data.decoratives, decorative_exists)), nil, dropped
end

return presets
