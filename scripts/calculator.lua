--- Works through the calculation queue (scripts/selection.lua) a little each
--- tick, within a work budget ("Work per tick") shared between the players with
--- calculations queued: each calculation's rails' votes, then its tiles, which
--- it sets (instant build) or builds as ghosts as it goes, all in one undo item
--- of the player's (scripts/undo.lua).
local cover = require("scripts.cover")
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

--- The kind (RailBowClear's toggles) of a tree, rock or cliff; nil for other
--- simple entities (rocks are those the deconstruction planner's rock filter counts).
--- @param e LuaEntity
--- @return string|nil
local function kind_of(e)
    if e.type == "tree" then return "trees" end
    if e.type == "cliff" then return "cliffs" end
    if e.prototype.count_as_rock_for_filtered_deconstruction then return "rocks" end
    return nil
end

--- Clears the trees, rocks and cliffs the preset clears (calculation.clear,
--- presets.clears) standing on some tiles, by the player: marked for
--- deconstruction, or with instant build removed at once, in the calculation's
--- undo item.
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param player LuaPlayer|nil
--- @param tiles {name: string, position: {x: number, y: number}}[]
local function clear(calculation, surface, player, tiles)
    -- (one search over the tiles' bounds, then only what stands on one of them)
    local at, x0, y0, x1, y1 = {}, math.huge, math.huge, -math.huge, -math.huge
    for _, t in ipairs(tiles) do
        local x, y = math.floor(t.position.x), math.floor(t.position.y)
        at[x .. "," .. y] = true
        x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + 1), math.max(y1, y + 1)
    end
    for _, e in ipairs(surface.find_entities_filtered { area = { { x0, y0 }, { x1, y1 } }, type = { "tree", "simple-entity", "cliff" } }) do
        local box, on = e.bounding_box, false
        for x = math.floor(box.left_top.x), math.ceil(box.right_bottom.x) - 1 do
            for y = math.floor(box.left_top.y), math.ceil(box.right_bottom.y) - 1 do
                on = on or at[x .. "," .. y] == true
            end
        end
        if on and presets.clears(calculation.clear, e.name, kind_of(e)) then
            local undo_index = player and undo.index(calculation.undo, player)
            if calculation.instant_build then
                e.destroy { raise_destroy = true, player = player, undo_index = undo_index }
            elseif not e.to_be_deconstructed() then
                e.order_deconstruction(calculation.force_index, player, undo_index)
            end
            if player then undo.after(calculation.undo, player) end
        end
    end
end

--- Deletes the decoratives the preset clears (calculation.decoratives,
--- presets.clears_decorative) on some tiles, at once, with ghosts too: robots
--- can't take decoratives away, and undo can't bring them back.
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param tiles {name: string, position: {x: number, y: number}}[]
local function clear_decoratives(calculation, surface, tiles)
    -- (one search over the tiles' bounds, then only those on one of them)
    local at, x0, y0, x1, y1 = {}, math.huge, math.huge, -math.huge, -math.huge
    for _, t in ipairs(tiles) do
        local x, y = math.floor(t.position.x), math.floor(t.position.y)
        at[x .. "," .. y] = true
        x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + 1), math.max(y1, y + 1)
    end
    for _, d in ipairs(surface.find_decoratives_filtered { area = { { x0, y0 }, { x1, y1 } } }) do
        local name, p = d.decorative.name, d.position
        if at[p.x .. "," .. p.y] and presets.clears_decorative(calculation.decoratives, name) then
            surface.destroy_decoratives { position = p, name = name }
        end
    end
end

--- A force selection: the cover to lay first under each tile whose ground can't
--- take it (scripts/cover.lua), as {name, position} lists, bottom layer first.
--- Tiles nothing can cover are left out of `tiles`; covered ones stay.
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param tiles {name: string, position: {x: number, y: number}}[]
--- @return {name: string, position: {x: number, y: number}}[][]  # layers
--- @return {name: string, position: {x: number, y: number}}[]    # the tiles that can go
--- @return table<table, true>                                   # those covered
local function covers(calculation, surface, tiles)
    local layers, kept, covered = { {}, {} }, {}, {}
    for _, t in ipairs(tiles) do
        local here = surface.get_tile(t.position.x, t.position.y).prototype
        local item_name = here.name ~= t.name and cover.item_of(prototypes.tile[t.name])
        local item = item_name and prototypes.item[item_name]
        if item and not cover.item_goes_on(item, here) then
            local plan = cover.choose(here, function(c) return cover.item_goes_on(item, c) end, calculation.cover, true)
            if plan then
                for i, c in ipairs(plan) do layers[i][#layers[i] + 1] = { name = c.tile, position = t.position } end
                kept[#kept + 1] = t
                covered[t] = true
            end
        else
            kept[#kept + 1] = t
        end
    end
    return layers, kept, covered
end

--- Sets some tiles (instant build) or builds tile ghosts for them, by the player,
--- in the calculation's undo item. Ghosts skip tiles that are that already, and
--- places a ghost can't go (water, for most tiles). A force selection lays cover
--- first where the ground can't take a tile. The null tile's places are cleared
--- instead (remove). Trees, rocks and cliffs on any of them go first, as the
--- preset says (clear), and its decoratives (clear_decoratives).
--- @param calculation RailBowCalculation
--- @param surface LuaSurface
--- @param tiles {name: string, position: {x: number, y: number}}[]  # positions: tile centres
local function lay(calculation, surface, tiles)
    local player = game.get_player(calculation.player_index)
    if not (player and player.valid) then player = nil end
    if calculation.clear and calculation.clear.on then clear(calculation, surface, player, tiles) end
    if calculation.decoratives and calculation.decoratives.on then clear_decoratives(calculation, surface, tiles) end
    local cleared, kept = {}, {}
    for _, t in ipairs(tiles) do
        if t.name == presets.NULL_TILE then cleared[#cleared + 1] = t.position else kept[#kept + 1] = t end
    end
    if #cleared > 0 then remove(calculation, surface, player, cleared) end
    tiles = kept
    if #tiles == 0 then return end
    local layers, covered = { {}, {} }, {}
    if calculation.cover then layers, tiles, covered = covers(calculation, surface, tiles) end
    if calculation.instant_build then
        for _, batch in ipairs({ layers[1], layers[2], tiles }) do
            if #batch > 0 then
                surface.set_tiles(batch, true, true, true, false, player, player and undo.index(calculation.undo, player))
                if player then undo.after(calculation.undo, player) end
            end
        end
        return
    end
    local force = calculation.force_index
    local function ghost(t)
        surface.create_entity {
            name = "tile-ghost", inner_name = t.name, position = t.position, force = force,
            player = player, undo_index = player and undo.index(calculation.undo, player),
        }
        if player then undo.after(calculation.undo, player) end
    end
    for _, layer in ipairs(layers) do
        for _, t in ipairs(layer) do ghost(t) end
    end
    for _, t in ipairs(tiles) do
        -- (a covered tile's ghost goes on its cover's ghost: robots lay the cover first)
        if covered[t] or surface.get_tile(t.position.x, t.position.y).name ~= t.name and surface.can_place_entity {
                name = "tile-ghost", inner_name = t.name, position = t.position, force = force,
                build_check_type = defines.build_check_type.blueprint_ghost, forced = true } then
            ghost(t)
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
