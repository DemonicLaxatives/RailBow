-- The loading bar's share done (scripts/progress.lua).
local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
local progress = require("scripts.progress")
local f = progress.fraction

local function near(a, b, msg) h.check(math.abs(a - b) < 1e-9, msg .. ": expected " .. b .. ", got " .. a) end

near(f(400, 0, 0, 0, 4), 0, "nothing done")
near(f(0, 0, 0, 0, 4), 1, "no rails: done")
-- Rails costing 400, half done with 50 cells: 100 cells estimated (cost 400).
near(f(400, 200, 50, 0, 4), 0.25, "half the rails, cells estimated")
near(f(400, 400, 100, 0, 4), 0.5, "the rails done")
near(f(400, 400, 100, 50, 4), 0.75, "half the cells")
near(f(400, 400, 100, 100, 4), 1, "all done")
near(f(400, 400, 0, 0, 4), 1, "rails that made no cells: done")
h.check(f(400, 400, 100, 999, 4) <= 1, "never over 1")
-- Cheaper cells: the tile phase counts for less.
near(f(400, 400, 100, 0, 1), 0.8, "the rail phase is most of the work")

-- Sharing a tick's budget: a fake step spends from each calculation's `work`.
local function step(c, budget)
    local spent = math.min(budget, c.work)
    c.work, c.got = c.work - spent, (c.got or 0) + spent
    return budget - spent, c.work <= 0
end
local function q(...)
    local out = {}
    for i, spec in ipairs({ ... }) do out[i] = { player_index = spec[1], work = spec[2], name = spec[3] } end
    return out
end
do
    local queue = q({ 1, 1000, "a1" }, { 1, 1000, "a2" }, { 2, 1000, "b1" })
    local a1, a2, b1 = queue[1], queue[2], queue[3]
    progress.share(queue, 100, step)
    h.equal(a1.got, 50, "two players: half each (player 1's first)")
    h.equal(b1.got, 50, "two players: half each (player 2's)")
    h.equal(a2.got, nil, "a player's second waits for their first")
    h.equal(#queue, 3, "none done")
end
do
    local queue = q({ 1, 10, "a1" }, { 1, 1000, "a2" }, { 2, 1000, "b1" }, { 3, 1000, "c1" })
    local a1, a2, b1, c1 = queue[1], queue[2], queue[3], queue[4]
    progress.share(queue, 90, step)
    h.equal(a1.got, 10, "a finished calculation's leftover goes to the player's next")
    h.equal(a2.got, 20, "  (their share: 30)")
    h.equal(b1.got + c1.got, 60, "the others: the rest")
    h.equal(#queue, 3, "the finished one left the queue")
    h.check(queue[1] == a2, "the rest in order")
end
do
    local queue = q({ 1, 5, "a1" }, { 2, 1000, "b1" })
    progress.share(queue, 100, step)
    h.equal(queue[1].got, 95, "what a player doesn't need goes to those after")
end
do
    -- (a step may overspend: what's left for the others shrinks)
    local queue = q({ 1, 1000 }, { 2, 1000 })
    local over = function(c, budget)
        local spent = c.player_index == 1 and 80 or budget
        c.got = spent
        return budget - spent, false
    end
    progress.share(queue, 100, over)
    h.equal(queue[1].got, 80, "player 1: overspent (80 of their 50)")
    h.equal(queue[2].got, 20, "player 2: the 20 left")
end

h.done("progress checks")
