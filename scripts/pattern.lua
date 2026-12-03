--- The tile pattern around rails: every rail piece votes, with its mask, for the
--- preset offset each tile around it should get; each tile takes the offset with
--- the most weight, and the preset's tile for that offset (none if the preset has
--- none there, so a band ends where the preset's tiles end).
---
--- Offsets are as the preset has them: negative on the left of the direction of
--- travel, positive on the right. Where trains may go both ways (no signals to
--- say otherwise), both sides take the positive offsets, mirrored.
---
--- No game access: the unit tests load this.
local masks = require("scripts.masks.masks")

local pattern = {}

--- How a rail is driven over, from its signals (scripts/direction.lua).
--- @enum DriveDirection
pattern.DRIVE = {
    normal = 1,          -- along the rail's own direction
    reversed = 2,        -- against it
    omnidirectional = 3, -- both ways (or unknown)
}

local offset_maps = {
    [pattern.DRIVE.normal] = function(d) return d end,
    [pattern.DRIVE.reversed] = function(d) return -d end,
    [pattern.DRIVE.omnidirectional] = function(d) return math.abs(d) end,
}

--- The preset offset a mask offset stands for, for a rail driven this way.
--- @param drive DriveDirection
--- @param d integer
--- @return integer
function pattern.map_offset(drive, d)
    return (offset_maps[drive] or offset_maps[pattern.DRIVE.omnidirectional])(d)
end

--- Whether a rail type has a mask (the rail types RailBow decorates).
--- @param rail_type string
--- @return boolean
function pattern.has_mask(rail_type)
    return masks[rail_type] ~= nil
end

--- Nearer offsets weigh (much) more.
local function weight(d)
    return 1 / (math.abs(d) ^ 6)
end

--- @class PatternAccumulator
--- @field map table<number, table<number, table<integer, number>>>  # x, y -> offset -> weight
--- @field cells {[1]: number, [2]: number}[]                        # the tiles in map, in the order first seen

--- @return PatternAccumulator
function pattern.new()
    return { map = {}, cells = {} }
end

--- Adds one rail piece's votes.
--- @param acc PatternAccumulator
--- @param rail_type string
--- @param direction defines.direction|integer  # the rail's direction
--- @param x number                 # its built position (position + 0.5), or that less an origin
--- @param y number
--- @param drive DriveDirection
--- @return boolean                 # false: no mask for this rail type and direction
function pattern.add_rail(acc, rail_type, direction, x, y, drive)
    local by_direction = masks[rail_type]
    local mask = by_direction and by_direction[direction]
    if not mask then return false end
    local map, cells = acc.map, acc.cells
    for d, tiles in pairs(mask) do
        local offset = pattern.map_offset(drive, d)
        local w = weight(d)
        for _, tile in pairs(tiles) do
            local tx, ty = x + tile.pos.x, y + tile.pos.y
            local column = map[tx]
            if not column then
                column = {}
                map[tx] = column
            end
            local weights = column[ty]
            if not weights then
                weights = {}
                column[ty] = weights
                cells[#cells + 1] = { tx, ty }
            end
            weights[offset] = (weights[offset] or 0) + (tile.o and w / 2 or w)
        end
    end
    return true
end

--- The offset with the most weight (0 when there's none).
--- @param weights table<integer, number>
--- @return integer
function pattern.vote(weights)
    local max, max_d = 0, 0
    for d, w in pairs(weights) do
        if w > max then
            max, max_d = w, d
        end
    end
    return max_d
end

local function round(x)
    return x >= 0 and math.floor(x + 0.5) or math.ceil(x - 0.5)
end

--- The weighted mean of the offsets, rounded (away from 0 at .5); 1 rather than 0.
--- @param weights table<integer, number>
--- @return integer
function pattern.average(weights)
    local total, sum = 0, 0
    for d, w in pairs(weights) do
        total = total + w
        sum = sum + w * d
    end
    if total == 0 then return 0 end
    local result = round(sum / total)
    if result == 0 then return 1 end
    return result
end

--- The offset nearest the rail (the smallest |d|) that has any weight.
--- @param weights table<integer, number>
--- @return integer
function pattern.nearest(weights)
    local min, min_d = math.huge, 0
    for d, w in pairs(weights) do
        if w > 0 and (math.abs(d) < min or (math.abs(d) == min and d > min_d)) then
            min, min_d = math.abs(d), d
        end
    end
    return min_d
end

--- How a tile's offset is chosen from its votes, by a preset's mode. Only
--- "vote" can be chosen in the game so far.
--- @type table<string, fun(weights: table<integer, number>): integer>
pattern.METHODS = {
    vote = pattern.vote,
    average = pattern.average,
    nearest = pattern.nearest,
}

--- The tiles for cells first..last (as many as there are, at most): those whose
--- chosen offset has a tile in the preset.
--- @param acc PatternAccumulator
--- @param tiles table<integer, string>  # the preset's tiles by offset
--- @param first integer
--- @param last integer
--- @param mode string|nil               # a key of METHODS (default "vote")
--- @return {name: string, position: {x: number, y: number}}[]
function pattern.pick(acc, tiles, first, last, mode)
    local method = pattern.METHODS[mode or "vote"] or pattern.vote
    local out = {}
    for i = first, math.min(last, #acc.cells) do
        local cell = acc.cells[i]
        local name = tiles[method(acc.map[cell[1]][cell[2]])]
        if name then
            out[#out + 1] = { name = name, position = { x = cell[1], y = cell[2] } }
        end
    end
    return out
end

return pattern
