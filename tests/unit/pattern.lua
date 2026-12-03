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

-- The vote: the offset with the most weight; nothing (0) when there's none.
h.equal(pattern.vote({ [2] = 0.1, [-3] = 0.5, [4] = 0.2 }), -3, "the heaviest offset wins")
h.equal(pattern.vote({}), 0, "no votes: offset 0")
h.equal(pattern.vote({ [1] = 0 }), 0, "only zero weights: offset 0")

-- The other ways to choose an offset (preset modes; only "vote" in the game so far).
h.equal(pattern.average({ [2] = 1, [4] = 1 }), 3, "average: the weighted mean")
h.equal(pattern.average({ [2] = 3, [4] = 1 }), 3, "average: 2.5 rounds away from 0")
h.equal(pattern.average({ [-2] = 1, [-3] = 1 }), -3, "average: -2.5 rounds away from 0")
h.equal(pattern.average({ [-1] = 1, [1] = 1 }), 1, "average: 0 becomes 1")
h.equal(pattern.average({}), 0, "average of nothing: 0")
h.equal(pattern.nearest({ [5] = 9, [-2] = 0.1, [3] = 1 }), -2, "nearest: the smallest |d|")
h.equal(pattern.nearest({ [-2] = 1, [2] = 1 }), 2, "nearest: a tie goes to the positive side")
h.equal(pattern.nearest({ [1] = 0, [4] = 1 }), 4, "nearest: offsets without weight don't count")
h.equal(pattern.nearest({}), 0, "nearest of nothing: 0")
h.check(pattern.METHODS.vote == pattern.vote and pattern.METHODS.average and pattern.METHODS.nearest, "the methods by mode")
do
    -- A cell with votes for +1 (heavy) and +4 (light): vote and nearest pick +1.
    local acc = { map = { [0] = { [0] = { [1] = 1, [4] = 0.5 } } }, cells = { { 0, 0 } } }
    local tiles = { [1] = "a", [2] = "b", [4] = "d" }
    h.equal(pattern.pick(acc, tiles, 1, 1)[1].name, "a", "pick: vote by default")
    h.equal(pattern.pick(acc, tiles, 1, 1, "average")[1].name, "b", "pick: average (2)")
    h.equal(pattern.pick(acc, tiles, 1, 1, "nearest")[1].name, "a", "pick: nearest")
    h.equal(pattern.pick(acc, tiles, 1, 1, "unknown")[1].name, "a", "pick: an unknown mode votes")
end

-- Picking a range of cells: clipped to the cells there are.
do
    local acc = pattern.new()
    pattern.add_rail(acc, "straight-rail", NORTH, 0, 0, D.normal)
    h.equal(#pattern.pick(acc, FULL, 1, 10), 10, "the first 10 cells")
    h.equal(#pattern.pick(acc, FULL, 35, 100), 6, "the last cells, past the end clipped")
    h.equal(#pattern.pick(acc, FULL, 41, 50), 0, "past the end: none")
end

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
