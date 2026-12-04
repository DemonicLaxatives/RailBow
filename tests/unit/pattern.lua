-- The tile pattern (scripts/pattern.lua): which preset offset, and so which
-- tile, each tile around the rails gets.
local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
local pattern = require("scripts.pattern")
local D = pattern.DRIVE
local NORTH = 0

-- A preset with a different tile at every offset: "t-10" .. "t10".
local FULL = {}
for d = -10, 10 do if d ~= 0 then FULL[d] = "t" .. d end end

--- The tiles laid, as {"x,y" = name}.
local function lay(rails, tiles)
    local acc = pattern.new()
    for _, r in ipairs(rails) do
        pattern.add_rail(acc, r[1], r[2], r[3], r[4], r[5])
    end
    local out = {}
    for _, t in ipairs(pattern.pick(acc, tiles, 1, #acc.cells)) do
        out[t.position.x .. "," .. t.position.y] = t.name
    end
    return out, acc
end

-- Offsets as the drive direction maps them.
h.equal(pattern.map_offset(D.normal, -3), -3, "normal keeps the offset")
h.equal(pattern.map_offset(D.reversed, -3), 3, "reversed swaps the sides")
h.equal(pattern.map_offset(D.omnidirectional, -3), 3, "both ways: the positive offset")
h.equal(pattern.map_offset(nil, -3), 3, "unknown: as both ways")

-- One straight rail, north, driven along its direction: the + offsets to the
-- west, the - offsets to the east, two tiles long, one band per offset.
do
    local laid = lay({ { "straight-rail", NORTH, 0, 0, D.normal } }, FULL)
    h.equal(h.count(laid), 40, "one straight rail: 20 offsets x 2 tiles")
    for d = 1, 10 do
        for _, y in ipairs({ -1, 0 }) do
            h.equal(laid[-d .. "," .. y], "t" .. d, "normal: +" .. d .. " at x=" .. -d)
            h.equal(laid[(d - 1) .. "," .. y], "t" .. -d, "normal: -" .. d .. " at x=" .. (d - 1))
        end
    end
end

-- Reversed (trains go against the rail's direction): the sides swap.
do
    local laid = lay({ { "straight-rail", NORTH, 0, 0, D.reversed } }, FULL)
    for d = 1, 10 do
        h.equal(laid[-d .. ",0"], "t" .. -d, "reversed: -" .. d .. " at x=" .. -d)
        h.equal(laid[(d - 1) .. ",0"], "t" .. d, "reversed: +" .. d .. " at x=" .. (d - 1))
    end
end

-- Both ways (no signals): the positive offsets on both sides, mirrored.
do
    local laid = lay({ { "straight-rail", NORTH, 0, 0, D.omnidirectional } }, FULL)
    h.equal(h.count(laid), 40, "both ways: still every tile")
    for d = 1, 10 do
        h.equal(laid[-d .. ",0"], "t" .. d, "both ways: +" .. d .. " west")
        h.equal(laid[(d - 1) .. ",0"], "t" .. d, "both ways: +" .. d .. " east")
    end
end

-- Where the preset has no tile, there's none: a band ends where the preset's
-- tiles end, and a gap in the preset is a gap on the ground.
do
    local laid = lay({ { "straight-rail", NORTH, 0, 0, D.normal } }, { [1] = "a", [2] = "b", [4] = "d", [-1] = "z" })
    h.equal(h.count(laid), 8, "4 offsets set: 4 x 2 tiles")
    h.equal(laid["-1,0"], "a", "+1")
    h.equal(laid["-2,0"], "b", "+2")
    h.equal(laid["-3,0"], nil, "+3 not set: no tile")
    h.equal(laid["-4,0"], "d", "+4")
    h.equal(laid["-5,0"], nil, "+5 not set: no tile (the band ends)")
    h.equal(laid["0,0"], "z", "-1")
    h.equal(laid["1,0"], nil, "-2 not set: no tile")
end

-- A line of rails: continuous bands, each tile listed once.
do
    local rails = {}
    for i = 0, 4 do rails[#rails + 1] = { "straight-rail", NORTH, 0, i * 2, D.normal } end
    local laid, acc = lay(rails, FULL)
    h.equal(h.count(laid), 5 * 40, "5 rails in a line: 200 tiles")
    h.equal(#acc.cells, 200, "each tile once in the cells")
    for y = -1, 8 do h.equal(laid["-3," .. y], "t3", "the +3 band unbroken at y=" .. y) end
end

-- The built position moves the pattern with it.
do
    local laid = lay({ { "straight-rail", NORTH, 10.5, 20.5, D.normal } }, FULL)
    h.equal(laid["7.5,20.5"], "t3", "rail at (10.5, 20.5): +3 at x=7.5")
end

-- Two rails side by side: where their bands meet, the nearer rail's offset wins
-- (weights fall off steeply with the offset).
do
    -- A at x=0, B at x=6, both north. Column x=2: A's -3, B's +4.
    local laid = lay({ { "straight-rail", NORTH, 0, 0, D.normal }, { "straight-rail", NORTH, 6, 0, D.normal } }, FULL)
    h.equal(laid["2,0"], "t-3", "between two rails: the nearer one's offset")
    -- Column x=3: A's -4, B's +3: B is nearer.
    h.equal(laid["3,0"], "t3", "between two rails: the other one nearer")
end

-- Choosing a tile's offset (pattern.choose), by mode.
local function w(d) return 1 / math.abs(d) ^ 6 end
h.equal(pattern.choose({}), 0, "no votes: offset 0")
h.equal(pattern.choose({ [1] = 0 }), 0, "only zero weights: offset 0")
-- nearest: the heaviest band, on its side
h.equal(pattern.choose({ [2] = w(2), [-3] = w(3), [4] = w(4) }), 2, "nearest: the nearest band")
h.equal(pattern.choose({ [-2] = w(2), [5] = w(5) }), -2, "nearest: on its side")
h.equal(pattern.choose({ [3] = w(3), [-3] = w(3) }), 3, "nearest: a tie between sides goes to the right")
h.equal(pattern.choose({ [3] = w(3) / 2, [-3] = w(3) }), -3, "nearest: the heavier side of the band")
h.equal(pattern.choose({ [2] = 1, [3] = 1 }), 2, "nearest: a tie between bands goes to the nearer")
h.equal(pattern.choose({ [2] = 0.5, [-2] = 0.5, [3] = 0.9 }), 2, "nearest: a band's weight is both sides'")
-- left / right: the preferred side over the other, where it reaches
h.equal(pattern.choose({ [1] = w(1), [-5] = w(5) }, "left"), -5, "left: a left vote wins, near rail or not")
h.equal(pattern.choose({ [1] = w(1), [-5] = w(5), [-3] = w(3) }, "left"), -3, "left: the nearest left band")
h.equal(pattern.choose({ [1] = w(1), [2] = w(2) }, "left"), 1, "left: no left vote: nearest")
h.equal(pattern.choose({ [1] = w(1), [-5] = w(5) }, "left", { left = 4, right = 10 }), 1, "left: beyond the preset's reach: nearest")
h.equal(pattern.choose({ [-1] = w(1), [5] = w(5) }, "right"), 5, "right: a right vote wins")
h.equal(pattern.choose({ [-1] = w(1), [5] = w(5) }, "right", { left = 10, right = 3 }), -1, "right: beyond the reach: nearest")
h.equal(pattern.choose({ [-1] = w(1), [5] = w(5) }, "bogus"), -1, "an unknown mode: nearest")

-- A preset's reach: its outermost tile on each side.
do
    local r = pattern.reach({ [-3] = "x", [-1] = "x", [1] = "x", [8] = "x" })
    h.equal(r.left, 3, "reach: left")
    h.equal(r.right, 8, "reach: right")
    h.equal(pattern.reach({}).left, 0, "reach: none")
end

-- Modes: the known ones; anything else (1.2.x's "vote", "average") is nearest.
h.equal(pattern.valid_mode("left"), "left", "valid_mode: left")
h.equal(pattern.valid_mode("right"), "right", "valid_mode: right")
h.equal(pattern.valid_mode("vote"), "nearest", "valid_mode: 1.2's vote -> nearest")
h.equal(pattern.valid_mode(nil), "nearest", "valid_mode: none -> nearest")
h.equal(#pattern.MODES, 3, "three modes")

-- Two one-way rails side by side, 6 apart, both driven along their direction
-- (+ offsets west, as above): A's left side (east of it) meets B's right side
-- (west of B). nearest splits the gap; left fills it with A's left bands, right
-- with B's right bands.
do
    local tiles = {}
    for d = 1, 10 do tiles[d], tiles[-d] = "r" .. d, "l" .. d end
    local function row(mode)
        local acc = pattern.new()
        pattern.add_rail(acc, "straight-rail", NORTH, 0, 0, D.normal)
        pattern.add_rail(acc, "straight-rail", NORTH, 6, 0, D.normal)
        local laid = {}
        for _, t in ipairs(pattern.pick(acc, tiles, 1, #acc.cells, mode)) do
            if t.position.y == 0 then laid[t.position.x] = t.name end
        end
        local out = {}
        for x = 1, 4 do out[#out + 1] = laid[x] end
        return table.concat(out, " ")
    end
    h.equal(row("nearest"), "l2 l3 r3 r2", "nearest: the gap split")
    h.equal(row("left"), "l2 l3 l4 l5", "left: A's left bands fill the gap")
    h.equal(row("right"), "r5 r4 r3 r2", "right: B's right bands fill the gap")
end

-- Picking a range of cells: clipped to the cells there are.
do
    local acc = pattern.new()
    pattern.add_rail(acc, "straight-rail", NORTH, 0, 0, D.normal)
    h.equal(#pattern.pick(acc, FULL, 1, 10), 10, "the first 10 cells")
    h.equal(#pattern.pick(acc, FULL, 35, 100), 6, "the last cells, past the end clipped")
    h.equal(#pattern.pick(acc, FULL, 41, 50), 0, "past the end: none")
end

-- What a rail costs in the work budget: its mask's tiles; 1 without one.
h.equal(pattern.rail_cost("straight-rail", NORTH), 40, "a straight rail, north: 40")
h.equal(pattern.rail_cost("straight-rail", 2), 72, "a diagonal: 72")
h.equal(pattern.rail_cost("rail-signal", NORTH), 1, "no mask: 1")

-- Rail types or directions without a mask add nothing.
do
    local acc = pattern.new()
    h.check(not pattern.add_rail(acc, "rail-signal", NORTH, 0, 0, D.normal), "a signal adds nothing")
    h.check(not pattern.add_rail(acc, "straight-rail", 8, 0, 0, D.normal), "direction 8 of a straight rail (same as 0) has no mask of its own")
    h.equal(#acc.cells, 0, "no cells")
end

-- Every rail type lays tiles, in every direction.
for _, t in ipairs({ "straight-rail", "half-diagonal-rail", "curved-rail-a", "curved-rail-b", "rail-ramp",
    "elevated-straight-rail", "elevated-half-diagonal-rail", "elevated-curved-rail-a", "elevated-curved-rail-b" }) do
    for dir = 0, 14, 2 do
        local acc = pattern.new()
        if pattern.add_rail(acc, t, dir, 0, 0, D.normal) then
            h.check(#pattern.pick(acc, FULL, 1, #acc.cells) == #acc.cells, t .. " " .. dir .. ": a tile for every cell (full preset)")
        end
    end
end

h.done("pattern checks")
