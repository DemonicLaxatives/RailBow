--- The calculations' work, in costs: what a tile costs, how a tick's work budget
--- is shared out between players (scripts/calculator.lua), and how far a
--- calculation has got, for the loading bar.
---
--- No game access: the unit tests load this.
local progress = {}

--- What deciding and laying one tile costs, in the work budget (a rail costs
--- its mask's tiles: pattern.rail_cost). About what the old defaults did per
--- tick: 50 rails of some 70 mask tiles, or 1000 tiles.
progress.CELL_COST = 4

--- Shares a tick's work budget between the players with calculations in the
--- queue: equally, in the order of their first calculation; what one doesn't
--- need goes to those after. Each player's calculations are worked on in order,
--- by `step(calculation, budget) -> budget left, done`. Done ones leave the queue.
--- @param queue {player_index: integer}[]
--- @param budget number
--- @param step fun(calculation: table, budget: number): number, boolean
function progress.share(queue, budget, step)
    local players, seen = {}, {}
    for _, calculation in ipairs(queue) do
        if not seen[calculation.player_index] then
            seen[calculation.player_index] = true
            players[#players + 1] = calculation.player_index
        end
    end
    local done = {}
    for k, player_index in ipairs(players) do
        local share = budget / (#players - k + 1)
        local left = share
        for _, calculation in ipairs(queue) do
            if left <= 0 then break end
            if calculation.player_index == player_index then
                local finished
                left, finished = step(calculation, left)
                done[calculation] = finished or nil
            end
        end
        budget = budget - (share - left)
    end
    for i = #queue, 1, -1 do
        if done[queue[i]] then table.remove(queue, i) end
    end
end

--- How far a calculation has got: the share of its work done, the rails' (their
--- masks' tiles), then the cells' (cell_cost each). While rails are still being
--- added, the cells to come are estimated from those the rails so far added.
--- @param rail_cost number       # all the calculation's rails
--- @param rail_cost_done number
--- @param cells integer          # cells (tiles to decide) so far
--- @param cells_done integer
--- @param cell_cost number
--- @return number  # 0..1
function progress.fraction(rail_cost, rail_cost_done, cells, cells_done, cell_cost)
    if rail_cost <= 0 then return 1 end
    local cells_total = cells
    if rail_cost_done > 0 and rail_cost_done < rail_cost then
        cells_total = cells * rail_cost / rail_cost_done
    end
    local total = rail_cost + cells_total * cell_cost
    local done = rail_cost_done + cells_done * cell_cost
    if total <= 0 then return 0 end
    return math.max(0, math.min(1, done / total))
end

return progress
