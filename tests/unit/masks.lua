-- The rail masks (scripts/masks/): every rail type and direction covers offsets
-- -10..10 (not 0), each offset a band on its own side, the bands farther out as
-- the offset grows, and every direction the one before turned by 90 degrees.
local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
local masks = require("scripts.masks.masks")
local pattern = require("scripts.pattern")

local DIRECTIONS = {
    ["straight-rail"] = { 0, 2, 4, 6 },
    ["half-diagonal-rail"] = { 0, 2, 4, 6 },
    ["curved-rail-a"] = { 0, 2, 4, 6, 8, 10, 12, 14 },
    ["curved-rail-b"] = { 0, 2, 4, 6, 8, 10, 12, 14 },
    ["rail-ramp"] = { 0, 4, 8, 12 },
}
local SAME_AS = {
    ["elevated-straight-rail"] = "straight-rail",
    ["elevated-half-diagonal-rail"] = "half-diagonal-rail",
    ["elevated-curved-rail-a"] = "curved-rail-a",
    ["elevated-curved-rail-b"] = "curved-rail-b",
}

local function key(x, y) return x .. "," .. y end
local function tile_set(tiles)
    local s = {}
    for _, t in ipairs(tiles) do s[key(t.pos.x, t.pos.y)] = (s[key(t.pos.x, t.pos.y)] or 0) + 1 end
    return s
end
-- A quarter turn clockwise (y points down), of a tile relative to the built
-- position (a tile corner): the tile (x, y) covers [x, x+1] x [y, y+1].
local function turned(tiles)
    local out = {}
    for _, t in ipairs(tiles) do out[#out + 1] = { pos = { x = -t.pos.y - 1, y = t.pos.x } } end
    return out
end
local function same_set(a, b)
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k, v in pairs(b) do if a[k] ~= v then return false end end
    return true
end
-- Mean distance from a band's tiles to the nearest tile of another band.
local function mean_distance(from, to)
    local sum = 0
    for _, a in ipairs(from) do
        local best = math.huge
        for _, b in ipairs(to) do
            local dx, dy = a.pos.x - b.pos.x, a.pos.y - b.pos.y
            best = math.min(best, dx * dx + dy * dy)
        end
        sum = sum + math.sqrt(best)
    end
    return sum / #from
end

-- The types: the ones with masks of their own, and the elevated ones sharing them.
for rail_type in pairs(DIRECTIONS) do h.check(pattern.has_mask(rail_type), rail_type .. " has a mask") end
for elevated, ground in pairs(SAME_AS) do
    h.check(masks[elevated] == masks[ground], elevated .. " uses the " .. ground .. " mask")
end
h.equal(h.count(masks), 9, "rail types with masks")
h.check(not pattern.has_mask("rail-signal"), "a signal has no mask")

for rail_type, directions in pairs(DIRECTIONS) do
    local by_direction = masks[rail_type]
    h.equal(h.count(by_direction), #directions, rail_type .. ": directions")
    for _, dir in ipairs(directions) do
        local mask = by_direction[dir]
        local where = rail_type .. " direction " .. dir
        h.check(mask, where .. " exists")
        if mask then
            h.equal(h.count(mask), 20, where .. ": offsets")
            local seen = {}
            for d = -10, 10 do
                if d ~= 0 then
                    local tiles = mask[d]
                    h.check(tiles and #tiles > 0, where .. " offset " .. d .. " has tiles")
                    for _, t in ipairs(tiles or {}) do
                        h.check(t.pos.x == math.floor(t.pos.x) and t.pos.y == math.floor(t.pos.y), where .. ": whole tiles")
                        h.check(type(t.o) == "boolean", where .. ": overlap flag")
                        local k = key(t.pos.x, t.pos.y)
                        h.check(not seen[k], where .. ": tile " .. k .. " in one offset only")
                        seen[k] = true
                    end
                end
            end
            -- Each side: +d nearer the +1 band than the -1 band, and the other way
            -- round; and the bands farther from the rail as |d| grows.
            for d = 2, 10 do
                h.check(mean_distance(mask[d], mask[1]) < mean_distance(mask[d], mask[-1]), where .. ": +" .. d .. " on the + side")
                h.check(mean_distance(mask[-d], mask[-1]) < mean_distance(mask[-d], mask[1]), where .. ": -" .. d .. " on the - side")
                h.check(mean_distance(mask[d], mask[1]) > mean_distance(mask[d - 1], mask[1]) or d == 2, where .. ": +" .. d .. " beyond +" .. (d - 1))
                h.check(mean_distance(mask[-d], mask[-1]) > mean_distance(mask[-(d - 1)], mask[-1]) or d == 2, where .. ": -" .. d .. " beyond -" .. (d - 1))
            end
            -- The direction 90 degrees on: this one turned.
            local next_mask = by_direction[(dir + 4) % 16]
            if next_mask then
                for d = -10, 10 do
                    if d ~= 0 then
                        h.check(same_set(tile_set(turned(mask[d])), tile_set(next_mask[d])),
                            where .. " offset " .. d .. ": direction " .. ((dir + 4) % 16) .. " is it turned")
                    end
                end
            end
        end
    end
end

-- Straight rail, north: each offset a column two tiles long beside the rail;
-- + to the west (x < 0), - to the east, offset 1 and -1 under the rail itself.
local north = masks["straight-rail"][0]
for d = 1, 10 do
    h.check(same_set(tile_set(north[d]), { [key(-d, -1)] = 1, [key(-d, 0)] = 1 }), "straight north +" .. d .. ": column x=" .. -d)
    h.check(same_set(tile_set(north[-d]), { [key(d - 1, -1)] = 1, [key(d - 1, 0)] = 1 }), "straight north -" .. d .. ": column x=" .. (d - 1))
end
-- Rail ramp, north (16 long): the other way round (+ east), as its front is the
-- other end; the drive directions make up for it (game test: tracks).
local ramp = masks["rail-ramp"][0]
for d = 1, 10 do
    h.check(#ramp[d] == 16 and ramp[d][1].pos.x == d - 1, "ramp north +" .. d .. ": column x=" .. (d - 1))
    h.check(#ramp[-d] == 16 and ramp[-d][1].pos.x == -d, "ramp north -" .. d .. ": column x=" .. -d)
end

h.done("mask checks")
