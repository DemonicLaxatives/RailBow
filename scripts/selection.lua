--- A selection with the RailBow selection tool becomes a calculation in the queue
--- (storage.railbow_calculation_queue), worked through by scripts/calculator.lua.
local drive_directions = require("scripts.direction")
local pattern = require("scripts.pattern")
local presets = require("scripts.presets")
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
--- @field rails LuaEntity[]
--- @field rail_cost number               # their work (pattern.rail_cost), for the loading bar
--- @field rail_cost_done number          # so far
--- @field drive DriveDirection[]         # per rail
--- @field origin {x: number, y: number}  # the first rail's built position: ghosts are built around it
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

--- Instant build: the player's per player setting, and only where the game lets
--- them build for free (cheat mode, the map editor, god mode).
--- @param player LuaPlayer
local function builds_instantly(player)
    if not settings.get_player_settings(player)["railbow-instant-build"].value then return false end
    return player.cheat_mode
        or player.controller_type == defines.controllers.editor
        or player.controller_type == defines.controllers.god
end

--- @param player LuaPlayer
--- @param entities LuaEntity[]
--- @return RailBowCalculation|nil  # nil: nothing to do (no rails, or no tiles in the preset)
local function set_up_calculation(player, entities)
    local tool = storage.railbow_tools[player.index]
    local preset = tool and presets.selected(tool)
    if not preset then return end
    local tiles, any = presets.usable_tiles(preset.tiles, function(name) return prototypes.tile[name] ~= nil end)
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
        instant_build = builds_instantly(player),
        tiles = tiles,
        mode = preset.mode,
        rails = rails,
        rail_cost = rail_cost,
        rail_cost_done = 0,
        drive = drive_directions.get_all(signals, rails),
        origin = built_position(rails[1]),
        acc = pattern.new(),
        next_rail = 1,
        next_cell = 1,
    }
    table.insert(storage.railbow_calculation_queue, calculation)
    status.update(player)
    return calculation
end

--- @param e EventData.on_player_selected_area
local function on_player_selected_area(e)
    if e.item ~= "railbow-selection-tool" then return end
    local player = game.get_player(e.player_index)
    if not player then return end
    set_up_calculation(player, e.entities)
end

local selection = {}

selection.built_position = built_position

selection.events = {
    [defines.events.on_player_selected_area] = on_player_selected_area,
}

return selection
