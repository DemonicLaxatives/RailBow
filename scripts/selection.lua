--- A selection with the RailBow selection tool becomes a calculation in the queue
--- (storage.railbow_calculation_queue), worked through by scripts/calculator.lua.
local drive_directions = require("scripts.direction")
local pattern = require("scripts.pattern")
local presets = require("scripts.presets")
local common = require("scripts.gui.common")
local settings_window = require("scripts.gui.settings_window")
local status = require("scripts.gui.status")

local signal_types = {
    ["rail-signal"] = true,
    ["rail-chain-signal"] = true,
}

--- @class RailBowCalculation
--- @field player_index integer
--- @field surface_index integer
--- @field force_index integer
--- @field instant_build boolean          # set the tiles, rather than build tile ghosts
--- @field tiles table<integer, string>   # the selected preset's (usable) tiles, as they were
--- @field mode string                    # and its mode (pattern.MODES)
--- @field cover string[]|nil              # a force selection: the player's cover items (empty: the defaults); nil: none laid
--- @field clear RailBowClear|nil         # and what it clears from the tiles laid, as it was
--- @field decoratives RailBowClearDecoratives|nil  # and the decoratives it clears from them
--- @field rails LuaEntity[]
--- @field rail_cost number               # their work (pattern.rail_cost), for the loading bar
--- @field rail_cost_done number          # so far
--- @field drive DriveDirection[]         # per rail
--- @field undo UndoTracking             # its undo item (scripts/undo.lua)
--- @field acc PatternAccumulator
--- @field next_rail integer              # the next rail to add to acc
--- @field next_cell integer              # the next tile of acc to build

--- The built position: a rail's position, shifted to its tiles' corner.
--- @param entity LuaEntity
--- @return {x: number, y: number}
local function built_position(entity)
    local p = entity.position
    return { x = p.x + 0.5, y = p.y + 0.5 }
end

--- Instant build: only where the game lets the player build for free (cheat
--- mode, the map editor, god mode), and in a development checkout, if the
--- settings window's Instant build is on.
--- @param player LuaPlayer
--- @param tool RailBowSelectionTool
local function builds_instantly(player, tool)
    if not settings_window.instant_build(tool) then return false end
    return player.cheat_mode
        or player.controller_type == defines.controllers.editor
        or player.controller_type == defines.controllers.god
end

--- @param player LuaPlayer
--- @param entities LuaEntity[]
--- @param force boolean|nil  # a force selection (shift + drag): cover where the ground can't take a tile
--- @return RailBowCalculation|nil  # nil: nothing to do (no rails, or no tiles in the preset)
local function set_up_calculation(player, entities, force)
    local tool = storage.railbow_tools[player.index]
    local preset = tool and presets.selected(tool)
    if not preset then return end
    local tiles, any = presets.usable_tiles(preset.tiles, common.placeable_tile)
    if not any then return end

    local signals, rails = {}, {}
    for _, entity in pairs(entities) do
        if entity.valid then
            if pattern.has_mask(entity.type) then
                rails[#rails + 1] = entity
            elseif signal_types[entity.type] then
                signals[#signals + 1] = entity
            end
        end
    end
    -- (signals alone: nothing to lay tiles around)
    if #rails == 0 then return end
    local rail_cost = 0
    for _, rail in ipairs(rails) do rail_cost = rail_cost + pattern.rail_cost(rail.type, rail.direction) end

    --- @type RailBowCalculation
    local calculation = {
        player_index = player.index,
        surface_index = rails[1].surface.index,
        force_index = player.force.index --[[@as integer]],
        instant_build = builds_instantly(player, tool),
        tiles = tiles,
        mode = preset.mode,
        cover = force and settings_window.cover_items(tool) or nil,
        clear = presets.valid_clear(preset.clear),
        decoratives = presets.valid_decoratives(preset.decoratives),
        rails = rails,
        rail_cost = rail_cost,
        rail_cost_done = 0,
        drive = drive_directions.get_all(signals, rails),
        undo = {},
        acc = pattern.new(),
        next_rail = 1,
        next_cell = 1,
    }
    table.insert(storage.railbow_calculation_queue, calculation)
    status.update(player)
    return calculation
end

--- @param e EventData.on_player_selected_area|EventData.on_player_alt_selected_area
--- @param force boolean|nil
local function on_selected(e, force)
    if e.item ~= "railbow-selection-tool" then return end
    local player = game.get_player(e.player_index)
    if not player then return end
    set_up_calculation(player, e.entities, force)
end

local selection = {}

selection.built_position = built_position

selection.events = {
    [defines.events.on_player_selected_area] = function(e) on_selected(e) end,
    -- (shift + drag: a force selection)
    [defines.events.on_player_alt_selected_area] = function(e) on_selected(e, true) end,
}

return selection
