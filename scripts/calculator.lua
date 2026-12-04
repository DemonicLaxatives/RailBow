--- Works through the calculation queue (scripts/selection.lua) a little each
--- tick, within a work budget ("Work per tick") shared between the players with
--- calculations queued: each calculation's rails' votes, then its tiles, which
--- it sets (instant build) or builds as ghosts as it goes.
local pattern = require("scripts.pattern")
local progress = require("scripts.progress")
local selection = require("scripts.selection")
local status = require("scripts.gui.status")

local calculator = {}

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

--- Works on a calculation until `budget` is spent (the last rail may overshoot
--- it) or it's done: its rails' votes, then its tiles, set or built as ghosts.
--- @param calculation RailBowCalculation
--- @param budget number
--- @return number   # the budget left (below 0: overspent)
--- @return boolean  # done
local function step(calculation, budget)
    local surface = game.get_surface(calculation.surface_index)
    if not surface then return budget, true end

    local rails, origin = calculation.rails, calculation.origin
    while budget > 0 and calculation.next_rail <= #rails do
        local i = calculation.next_rail
        local rail = rails[i]
        -- (a rail removed since the selection is skipped)
        if rail.valid then
            local p = selection.built_position(rail)
            if not calculation.instant_build then
                p.x, p.y = p.x - origin.x, p.y - origin.y
            end
            pattern.add_rail(calculation.acc, rail.type, rail.direction, p.x, p.y, calculation.drive[i])
            local cost = pattern.rail_cost(rail.type, rail.direction)
            budget = budget - cost
            calculation.rail_cost_done = calculation.rail_cost_done + cost
        end
        calculation.next_rail = i + 1
    end

    local cells = calculation.acc.cells
    if budget > 0 and calculation.next_rail > #rails and calculation.next_cell <= #cells then
        local first = calculation.next_cell
        local last = math.min(first + math.ceil(budget / progress.CELL_COST) - 1, #cells)
        local tiles = pattern.pick(calculation.acc, calculation.tiles, first, last, calculation.mode)
        calculation.next_cell = last + 1
        budget = budget - (last - first + 1) * progress.CELL_COST
        if #tiles > 0 then
            if calculation.instant_build then
                surface.set_tiles(tiles)
            else
                build_ghosts(calculation, surface, tiles)
            end
        end
    end
    return budget, calculation.next_rail > #rails and calculation.next_cell > #cells
end

--- One tick's work: "Work per tick", shared between the players (progress.share).
local function work()
    local queue = storage.railbow_calculation_queue
    if not queue or #queue == 0 then return end
    progress.share(queue, settings.global["railbow-work-per-tick"].value --[[@as number]], step)
    -- (the loading bars; with the queue empty, "ready" one last time)
    status.update_all()
end

calculator.events = {
    [defines.events.on_tick] = work,
}

return calculator
