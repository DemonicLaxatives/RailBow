--- How far a calculation has got, for the loading bar: the share of its ticks
--- done. The rail phase takes rails / rails_per_tick ticks, the tile phase
--- cells / tiles_per_tick; while rails are still being added, the cells to come
--- are estimated from those the rails so far added.
---
--- No game access: the unit tests load this.
local progress = {}

--- @param rails integer           # rails in the calculation
--- @param rails_done integer
--- @param cells integer           # cells (tiles to decide) so far
--- @param cells_done integer
--- @param rails_per_tick number
--- @param tiles_per_tick number
--- @return number  # 0..1
function progress.fraction(rails, rails_done, cells, cells_done, rails_per_tick, tiles_per_tick)
    if rails <= 0 then return 1 end
    local cells_total = cells
    if rails_done > 0 and rails_done < rails then
        cells_total = cells * rails / rails_done
    end
    local total = rails / rails_per_tick + cells_total / tiles_per_tick
    local done = rails_done / rails_per_tick + cells_done / tiles_per_tick
    if total <= 0 then return 0 end
    return math.max(0, math.min(1, done / total))
end

return progress
