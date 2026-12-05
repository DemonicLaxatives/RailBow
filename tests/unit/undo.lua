-- Finding a calculation's undo item again (scripts/undo.lua), on a fake undo stack.
local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
_G.game = { tick = 1 }
local undo = require("scripts.undo")

-- The stack: items top first, each one action's tags.
local items = {}
local stack = {
    get_undo_item_count = function() return #items end,
    get_undo_tag = function(i, _, name) return items[i][name] end,
    set_undo_tag = function(i, _, name, value) items[i][name] = value end,
}
local player = { index = 1, undo_redo_stack = stack }
local function push() table.insert(items, 1, {}) end
local function pop() table.remove(items, 1) end

push() -- an older item of the player's
local tracking = {}
h.equal(undo.index(tracking, player), 0, "no item yet: a new one")
push() -- the first action starts ours
undo.after(tracking, player)
h.equal(undo.index(tracking, player), 1, "ours on top")
push() -- the player builds something
h.equal(undo.index(tracking, player), 2, "pushed down by the player's item")
pop() -- and undoes it
h.equal(undo.index(tracking, player), 1, "back on top once the player's item is undone")
pop() -- ours undone
h.equal(undo.index(tracking, player), 0, "ours undone: a new one")

h.done("undo checks")
