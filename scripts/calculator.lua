--- Works through the calculation queue (scripts/selection.lua) a little each
--- tick, within a work budget ("Work per tick") shared between the players with
--- calculations queued: each calculation's rails' votes, then its tiles, which
--- it sets (instant build) or builds as ghosts as it goes, all in one undo item
--- of the player's (scripts/undo.lua).
local pattern = require("scripts.pattern")
local presets = require("scripts.presets")
local progress = require("scripts.progress")
local selection = require("scripts.selection")
local status = require("scripts.gui.status")
local undo = require("scripts.undo")

local calculator = {}

--- The null tile's places: the floor there (a minable tile) taken away, by the
--- player: marked for deconstruction, or with instant build the tile underneath
--- put back (where the game knows one), in the calculation's undo item. (Marking
--- a tile takes no undo index, and adds nothing to the undo stack.)
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param player LuaPlayer|nil
--- @param positions {x: number, y: number}[]
local function remove(calculation, surface, player, positions)
    local force = calculation.force_index
    for _, p in ipairs(positions) do
        local tile = surface.get_tile(p.x, p.y)
        if tile.prototype.mineable_properties.minable then
            if calculation.instant_build then
                local under = tile.hidden_tile
                if under then
                    surface.set_tiles({ { name = under, position = p } }, true, true, true, false, player,
                        player and undo.index(calculation.undo, player))
                    if player then undo.after(calculation.undo, player) end
                end
            elseif not tile.to_be_deconstructed() then
                tile.order_deconstruction(force, player)
            end
        end
    end
end

--- Sets some tiles (instant build) or builds tile ghosts for them, by the player,
--- in the calculation's undo item. Ghosts skip tiles that are that already, and
--- places a ghost can't go (water, for most tiles). The null tile's places are
--- cleared instead (remove).
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param tiles {name: string, position: {x: number, y: number}}[]  # positions: tile centres
local function lay(calculation, surface, tiles)
    local player = game.get_player(calculation.player_index)
    if not (player and player.valid) then player = nil end
    local cleared, kept = {}, {}
    for _, t in ipairs(tiles) do
        if t.name == presets.NULL_TILE then cleared[#cleared + 1] = t.position else kept[#kept + 1] = t end
    end
    if #cleared > 0 then remove(calculation, surface, player, cleared) end
    tiles = kept
    if #tiles == 0 then return end
    if calculation.instant_build then
        local index = player and undo.index(calculation.undo, player)
        surface.set_tiles(tiles, true, true, true, false, player, index)
        if player then undo.after(calculation.undo, player) end
        return
    end
    local force = calculation.force_index
    for _, t in ipairs(tiles) do
        if surface.get_tile(t.position.x, t.position.y).name ~= t.name and surface.can_place_entity {
                name = "tile-ghost", inner_name = t.name, position = t.position, force = force,
                build_check_type = defines.build_check_type.blueprint_ghost, forced = true } then
            surface.create_entity {
                name = "tile-ghost", inner_name = t.name, position = t.position, force = force,
                player = player, undo_index = player and undo.index(calculation.undo, player),
            }
            if player then undo.after(calculation.undo, player) end
        end
    end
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

    local rails = calculation.rails
    while budget > 0 and calculation.next_rail <= #rails do
        local i = calculation.next_rail
        local rail = rails[i]
        -- (a rail removed since the selection is skipped)
        if rail.valid then
            local p = selection.built_position(rail)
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
        if #tiles > 0 then lay(calculation, surface, tiles) end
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
