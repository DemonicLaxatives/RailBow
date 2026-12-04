--- The tile pattern around rails: every rail piece votes, with its mask, for the
--- preset offset each tile around it should get; each tile takes an offset from
--- its votes (pattern.choose, by the preset's mode), and the preset's tile for it
--- (none if the preset has none there, so a band ends where the preset's tiles
--- end).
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

--- What adding a rail costs, in scripts/calculator.lua's work budget: the tiles
--- its mask covers (1 without a mask).
--- @param rail_type string
--- @param direction defines.direction|integer
--- @return integer
function pattern.rail_cost(rail_type, direction)
    local mask = masks[rail_type] and masks[rail_type][direction]
    if not mask then return 1 end
    local n = 0
    for _, tiles in pairs(mask) do n = n + #tiles end
    return n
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

--- How a tile's offset is chosen from the votes it got (a preset's mode):
---   nearest  the nearest rail's band, on its side
---   left     where any rail votes for a left offset the preset reaches (up to
---            its outermost left tile), the nearest of those: the left sides
---            are laid over the right ones. Where sides meet (one-way tracks side
---            by side, a crossing), the left side's bands run on up to the other
---            rail, and the right side's start past the left side's outermost
---            band: a straight seam
---   right    the same, the right side over the left
--- Rails driven both ways have both sides positive: "right" sides to them.
--- Nearest means most weight: by band (|offset|), both sides together; ties go
--- to the nearer band, then to the right side, so the result never depends on
--- the order of the votes.
pattern.MODES = { "nearest", "left", "right" }
local known_modes = { nearest = true, left = true, right = true }

--- A mode, or "nearest" for an unknown one (1.2.x presets say "vote").
--- @param mode any
--- @return string
function pattern.valid_mode(mode)
    return known_modes[mode] and mode or "nearest"
end

--- The band (|offset|) with the most weight among votes on one side (sign -1 or
--- 1, bands up to `reach`) or both (sign nil); ties to the nearer band. 0 when
--- there's none.
--- @param weights table<integer, number>
--- @param sign integer|nil
--- @param reach integer|nil
--- @return integer
local function heaviest_band(weights, sign, reach)
    local by_band = {}
    for d, w in pairs(weights) do
        if w > 0 and (not sign or ((d < 0) == (sign < 0) and (d < 0 and -d or d) <= reach)) then
            local k = d < 0 and -d or d
            by_band[k] = (by_band[k] or 0) + w
        end
    end
    local band, best = 0, 0
    for k, w in pairs(by_band) do
        if w > best or (w == best and k < band) then band, best = k, w end
    end
    return band
end

--- How far a preset reaches on each side: its outermost tile's |offset| (0: none).
--- @param tiles table<integer, string>
--- @return {left: integer, right: integer}
function pattern.reach(tiles)
    local out = { left = 0, right = 0 }
    for d in pairs(tiles) do
        if d < 0 and -d > out.left then out.left = -d end
        if d > 0 and d > out.right then out.right = d end
    end
    return out
end

--- The offset a tile takes from its votes (0 when there's none).
--- @param weights table<integer, number>  # weight by offset
--- @param mode string|nil                 # a mode (default "nearest")
--- @param reach {left: integer, right: integer}|nil  # pattern.reach of the preset (left / right modes; default 10)
--- @return integer
function pattern.choose(weights, mode, reach)
    if mode == "left" then
        local band = heaviest_band(weights, -1, reach and reach.left or 10)
        if band > 0 then return -band end
    elseif mode == "right" then
        local band = heaviest_band(weights, 1, reach and reach.right or 10)
        if band > 0 then return band end
    end
    local band = heaviest_band(weights, nil)
    if band == 0 then return 0 end
    return (weights[-band] or 0) > (weights[band] or 0) and -band or band
end

--- The tiles for cells first..last (as many as there are, at most): those whose
--- chosen offset has a tile in the preset.
--- @param acc PatternAccumulator
--- @param tiles table<integer, string>  # the preset's tiles by offset
--- @param first integer
--- @param last integer
--- @param mode string|nil               # a mode (default "nearest")
--- @return {name: string, position: {x: number, y: number}}[]
function pattern.pick(acc, tiles, first, last, mode)
    local reach = pattern.reach(tiles)
    local out = {}
    for i = first, math.min(last, #acc.cells) do
        local cell = acc.cells[i]
        local name = tiles[pattern.choose(acc.map[cell[1]][cell[2]], mode, reach)]
        if name then
            out[#out + 1] = { name = name, position = { x = cell[1], y = cell[2] } }
        end
    end
    return out
end

return pattern
