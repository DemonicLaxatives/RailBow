--- Works through the calculation queue (scripts/selection.lua), the first
--- calculation only, a little each tick: first its rails' votes ("Rail
--- calculations per tick"), then its tiles ("Tile calculations per tick"), which
--- it sets (instant build) or builds as ghosts as it goes.
local pattern = require("scripts.pattern")
local selection = require("scripts.selection")
local status = require("scripts.gui.status")

--- Tile ghosts for some tiles, by building a blueprint of them around `origin`
--- (positions relative to it), as the player would.
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param tiles {name: string, position: {x: number, y: number}}[]
local function build_ghosts(calculation, surface, tiles)
    local inventory = game.create_inventory(1)
    inventory.insert({ name = "blueprint", count = 1 })
    local blueprint = inventory[1]
    blueprint.blueprint_absolute_snapping = true
    blueprint.blueprint_snap_to_grid = { x = 1, y = 1 }
    blueprint.blueprint_position_relative_to_grid = { x = 0, y = 0 }
    blueprint.set_blueprint_tiles(tiles)
    local player = game.get_player(calculation.player_index)
    blueprint.build_blueprint {
        surface = surface,
        force = calculation.force_index,
        position = calculation.origin,
        build_mode = defines.build_mode.forced,
        by_player = player and player.valid and player or nil,
    }
    inventory.destroy()
end

--- One tick's work on a calculation.
--- @param calculation RailBowCalculation
--- @return boolean  # done
local function step(calculation)
    local surface = game.get_surface(calculation.surface_index)
    if not surface then return true end

    local rails = calculation.rails
    if calculation.next_rail <= #rails then
        local per_tick = settings.global["railbow-rail-calculations-per-tick"].value --[[@as integer]]
        local last = math.min(calculation.next_rail + per_tick - 1, #rails)
        local origin = calculation.origin
        for i = calculation.next_rail, last do
            local rail = rails[i]
            -- (a rail removed since the selection is skipped)
            if rail.valid then
                local p = selection.built_position(rail)
                if not calculation.instant_build then
                    p.x, p.y = p.x - origin.x, p.y - origin.y
                end
                pattern.add_rail(calculation.acc, rail.type, rail.direction, p.x, p.y, calculation.drive[i])
            end
        end
        calculation.next_rail = last + 1
        return false
    end

    local cells = calculation.acc.cells
    if calculation.next_cell <= #cells then
        local per_tick = settings.global["railbow-tile-calculations-per-tick"].value --[[@as integer]]
        local last = math.min(calculation.next_cell + per_tick - 1, #cells)
        local tiles = pattern.pick(calculation.acc, calculation.tiles, calculation.next_cell, last, calculation.mode)
        calculation.next_cell = last + 1
        if #tiles > 0 then
            if calculation.instant_build then
                surface.set_tiles(tiles)
            else
                build_ghosts(calculation, surface, tiles)
            end
        end
        return calculation.next_cell > #cells
    end
    return true
end

local function work()
    local queue = storage.railbow_calculation_queue
    local calculation = queue and queue[1]
    if not calculation then return end
    if step(calculation) then
        table.remove(queue, 1)
    end
    -- (the loading bars; with the queue empty, "ready" one last time)
    status.update_all()
end

local calculator = {}

calculator.events = {
    [defines.events.on_tick] = work,
}

return calculator
