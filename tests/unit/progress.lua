-- The loading bar's share done (scripts/progress.lua).
local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
local progress = require("scripts.progress")
local f = progress.fraction

local function near(a, b, msg) h.check(math.abs(a - b) < 1e-9, msg .. ": expected " .. b .. ", got " .. a) end

near(f(10, 0, 0, 0, 5, 100), 0, "nothing done")
near(f(0, 0, 0, 0, 5, 100), 1, "no rails: done")
-- 10 rails at 5 a tick (2 ticks), 5 done with 100 cells: 200 cells estimated (2 ticks).
near(f(10, 5, 100, 0, 5, 100), 0.25, "half the rails, cells estimated")
near(f(10, 10, 200, 0, 5, 100), 0.5, "the rails done: 2 of 4 ticks")
near(f(10, 10, 200, 100, 5, 100), 0.75, "half the cells")
near(f(10, 10, 200, 200, 5, 100), 1, "all done")
near(f(10, 10, 0, 0, 5, 100), 1, "rails that made no cells: done")
h.check(f(10, 10, 200, 999, 5, 100) <= 1, "never over 1")
-- More per tick for tiles: the tile phase counts for less.
near(f(10, 10, 200, 0, 5, 1000), 2 / 2.2, "the rail phase is most of the ticks")

h.done("progress checks")
