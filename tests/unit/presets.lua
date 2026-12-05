-- A player's presets (scripts/presets.lua): the list, and exchange strings' contents.
local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
local presets = require("scripts.presets")

local TILES = { ["stone-path"] = true, ["concrete"] = true, ["refined-concrete"] = true }
local function exists(name) return TILES[name] == true end

local function tool_with(n, selected)
    local tool = presets.new_tool()
    for i = 2, n do presets.add(tool, { [1] = "concrete" }, "p" .. i) end
    tool.presets[1].name = "p1"
    tool.selected_preset = selected or 1
    return tool
end
local function names(tool)
    local out = {}
    for i, p in ipairs(tool.presets) do out[i] = p.name end
    return table.concat(out, " ")
end

-- A new player: one empty preset, "Default", selected.
do
    local tool = presets.new_tool()
    h.equal(#tool.presets, 1, "new tool: one preset")
    h.equal(tool.presets[1].name, "Default", "new tool: named Default")
    h.equal(h.count(tool.presets[1].tiles), 0, "new tool: no tiles")
    h.equal(tool.selected_preset, 1, "new tool: the first selected")
    h.equal(tool.presets[1].mode, "nearest", "mode nearest")
end

-- With the built-ins: those whose tiles all exist, after Default.
do
    local tool, keys = presets.new_tool(function(name)
        -- (color-coding's tiles: <kind>-<colour>)
        return not (name:find("^concrete%-") or name:find("^refined%-concrete%-") or name:find("^stone%-path%-"))
    end)
    h.equal(#tool.presets, 3, "built-ins: Default and the two base ones")
    h.equal(table.concat(keys, " "), "default hazard-edges stone-path", "built-ins: their name keys")
    h.equal(tool.presets[3].tiles[-2], "stone-path", "built-ins: the tiles")
    h.equal(#presets.new_tool(function() return true end).presets, 8, "built-ins: color-coding's too, with its tiles")
end

-- Swapping sides: the tiles mirrored, left side first becomes right side first.
do
    local preset = presets.new("p", { [-3] = "concrete", [1] = "stone-path", [2] = "concrete" }, "left")
    presets.swap_sides(preset)
    h.equal(preset.tiles[3], "concrete", "swap: left to right")
    h.equal(preset.tiles[-1], "stone-path", "swap: right to left")
    h.equal(preset.tiles[-3], nil, "swap: the old place empty")
    h.equal(h.count(preset.tiles), 3, "swap: as many tiles")
    h.equal(preset.mode, "right", "swap: right side first")
    presets.swap_sides(preset)
    h.equal(preset.mode, "left", "swap: and back")
    local nearest = presets.new("n", {}, "nearest")
    presets.swap_sides(nearest)
    h.equal(nearest.mode, "nearest", "swap: nearest stays")
end

-- Clearing: on, the kinds ticked, then a blacklist (default) or a whitelist.
do
    local d = presets.default_clear()
    h.equal(d.on, false, "clear: off by default")
    h.equal(d.list, "blacklist", "clear: an empty blacklist by default")
    h.equal(presets.clears(d, "tree-01", "trees"), false, "clear: the default clears nothing (off)")
    d.on = true
    h.equal(presets.clears(d, "tree-01", "trees") and presets.clears(d, "big-rock", "rocks") and presets.clears(d, "cliff", "cliffs"),
        true, "clear: on, an empty blacklist clears everything")
    h.equal(presets.clears(d, "wreck", nil), false, "clear: but nothing of no kind (a non-rock simple entity)")
    local c = presets.valid_clear({ on = true, rocks = false, entities = { "tree-02", "tree-02", 5, "gone" } },
        function(name) return name ~= "gone" end)
    h.equal(table.concat(c.entities, ","), "tree-02", "clear: duplicates, non-names and unknown entities out")
    h.equal(c.trees and c.cliffs and c.list == "blacklist", true, "clear: what's missing takes the default")
    h.equal(presets.clears(c, "tree-01", "trees"), true, "clear: blacklist: an unlisted tree")
    h.equal(presets.clears(c, "tree-02", "trees"), false, "clear: blacklist: a listed one spared")
    h.equal(presets.clears(c, "big-rock", "rocks"), false, "clear: rocks not ticked")
    c.list, c.entities = "whitelist", {}
    h.equal(presets.clears(c, "tree-01", "trees"), false, "clear: an empty whitelist clears nothing")
    c.entities = { "tree-02", "huge-rock" }
    h.equal(presets.clears(c, "tree-02", "trees"), true, "clear: whitelist: a listed one")
    h.equal(presets.clears(c, "tree-01", "trees"), false, "clear: whitelist: not an unlisted one")
    h.equal(presets.clears(c, "huge-rock", "rocks"), false, "clear: whitelist: listed, but its kind not ticked")
    c.on = false
    h.equal(presets.clears(c, "tree-02", "trees"), false, "clear: off")
    h.equal(presets.clears(nil, "tree-01", "trees"), false, "clear: none")
    h.equal(presets.valid_clear({ on = false }), nil, "clear: the defaults are nil")
    h.equal(presets.valid_clear("junk"), nil, "clear: junk is nil")
    -- (copies and exchange strings carry it)
    local tool = presets.new_tool()
    tool.presets[1].clear = presets.valid_clear({ on = true, rocks = false, entities = { "tree-01" } })
    local copy = tool.presets[presets.copy(tool, 1)]
    h.equal(copy.clear.on and not copy.clear.rocks, true, "clear: copied")
    copy.clear.entities[1] = "changed"
    h.equal(tool.presets[1].clear.entities[1], "tree-01", "clear: the copy its own")
    local back = presets.from_exchange(presets.to_exchange(tool.presets[1]), exists, function(name) return name == "tree-01" end)
    h.equal(back.clear.on and back.clear.entities[1], "tree-01", "clear: through an exchange string")
    h.equal(presets.from_exchange({ name = "old", tiles = {} }, exists).clear, nil, "clear: 1.2.5 strings have none")
end

-- Clearing decoratives: on, then a blacklist (default) or a whitelist.
do
    local d = presets.default_decoratives()
    h.equal(d.on, false, "decoratives: off by default")
    h.equal(d.list, "blacklist", "decoratives: an empty blacklist by default")
    h.equal(presets.clears_decorative(d, "green-bush-mini"), false, "decoratives: the default clears nothing (off)")
    d.on = true
    h.equal(presets.clears_decorative(d, "green-bush-mini"), true, "decoratives: on, an empty blacklist clears everything")
    local c = presets.valid_decoratives({ on = true, decoratives = { "sand-decal", "sand-decal", 5, "gone" } },
        function(name) return name ~= "gone" end)
    h.equal(table.concat(c.decoratives, ","), "sand-decal", "decoratives: duplicates, non-names and unknown ones out")
    h.equal(c.list, "blacklist", "decoratives: what's missing takes the default")
    h.equal(presets.clears_decorative(c, "green-bush-mini"), true, "decoratives: blacklist: an unlisted one")
    h.equal(presets.clears_decorative(c, "sand-decal"), false, "decoratives: blacklist: a listed one spared")
    c.list, c.decoratives = "whitelist", {}
    h.equal(presets.clears_decorative(c, "sand-decal"), false, "decoratives: an empty whitelist clears nothing")
    c.decoratives = { "sand-decal" }
    h.equal(presets.clears_decorative(c, "sand-decal"), true, "decoratives: whitelist: a listed one")
    h.equal(presets.clears_decorative(c, "green-bush-mini"), false, "decoratives: whitelist: not an unlisted one")
    c.on = false
    h.equal(presets.clears_decorative(c, "sand-decal"), false, "decoratives: off")
    h.equal(presets.clears_decorative(nil, "sand-decal"), false, "decoratives: none")
    h.equal(presets.valid_decoratives({ on = false }), nil, "decoratives: the defaults are nil")
    h.equal(presets.valid_decoratives("junk"), nil, "decoratives: junk is nil")
    -- (new presets, copies and exchange strings carry it)
    h.equal(presets.new("n", {}, nil, nil, { on = true }).decoratives.on, true, "decoratives: a new preset's")
    local tool = presets.new_tool()
    tool.presets[1].decoratives = presets.valid_decoratives({ on = true, list = "whitelist", decoratives = { "sand-decal" } })
    local copy = tool.presets[presets.copy(tool, 1)]
    h.equal(copy.decoratives.on and copy.decoratives.list, "whitelist", "decoratives: copied")
    copy.decoratives.decoratives[1] = "changed"
    h.equal(tool.presets[1].decoratives.decoratives[1], "sand-decal", "decoratives: the copy its own")
    local back = presets.from_exchange(presets.to_exchange(tool.presets[1]), exists, nil, function(name) return name == "sand-decal" end)
    h.equal(back.decoratives.on and back.decoratives.decoratives[1], "sand-decal", "decoratives: through an exchange string")
    h.equal(presets.from_exchange({ name = "old", tiles = {} }, exists).decoratives, nil, "decoratives: 1.2.5 strings have none")
    tool.presets[2].decoratives = { on = "junk", decoratives = 5 }
    presets.repair(tool)
    h.equal(tool.presets[2].decoratives, nil, "decoratives: a broken one from a save, the defaults")
end

-- Hiding: never the selected one shown hidden, never the last shown one.
do
    local tool = tool_with(4, 2)
    h.equal(presets.set_hidden(tool, 3, true), true, "hide: another preset")
    h.equal(table.concat(presets.visible(tool), ","), "1,2,4", "hide: gone from the drop-down")
    h.equal(presets.select(tool, 3), false, "hide: a hidden one can't be selected")
    h.equal(presets.set_hidden(tool, 2, true), true, "hide: the selected one")
    h.equal(tool.selected_preset, 1, "hide: the nearest shown one before it selected")
    h.equal(presets.set_hidden(tool, 1, true), true, "hide: the first")
    h.equal(tool.selected_preset, 4, "hide: none before, the one after")
    h.equal(presets.can_hide(tool, 4), false, "hide: not the last shown one")
    h.equal(presets.set_hidden(tool, 4, true), false, "hide: refused")
    h.equal(presets.delete(tool, 4), true, "hide: delete the only shown one")
    h.equal(tool.selected_preset, 3, "hide: the one before selected")
    h.equal(tool.presets[3].hidden, nil, "hide: and shown again")
    h.equal(presets.set_hidden(tool, 1, false), true, "show again")
    h.equal(presets.to_exchange(tool.presets[2]).hidden, nil, "hide: not in exchange strings")
    tool.presets[3].hidden = true
    presets.repair(tool)
    h.equal(tool.presets[3].hidden, nil, "hide: repair shows the selected one")
end

-- Adding: at the end, "Preset <n>" unless named.
do
    local tool = presets.new_tool()
    h.equal(presets.add(tool), 2, "add: index 2")
    h.equal(tool.presets[2].name, "Preset 2", "add: default name")
    h.equal(h.count(tool.presets[2].tiles), 0, "add: empty")
    h.equal(presets.add(tool, { [3] = "concrete" }, "mine"), 3, "add named: index 3")
    h.equal(tool.presets[3].name, "mine", "add named: the name")
    h.equal(tool.presets[3].tiles[3], "concrete", "add named: the tiles")
    h.equal(tool.selected_preset, 1, "add: the selection stays")
end

-- Copying: at the end, "<name> - copy", tiles copied (not shared).
do
    local tool = tool_with(2)
    tool.presets[2].tiles = { [-2] = "stone-path", [5] = "concrete" }
    local i = presets.copy(tool, 2)
    h.equal(i, 3, "copy: index 3")
    h.equal(tool.presets[3].name, "p2 - copy", "copy: name")
    h.equal(tool.presets[3].tiles[-2], "stone-path", "copy: tiles")
    tool.presets[3].tiles[-2] = "concrete"
    h.equal(tool.presets[2].tiles[-2], "stone-path", "copy: the original unchanged by changes to the copy")
    h.equal(presets.copy(tool, 9), nil, "copy of no preset: nil")
    h.equal(#tool.presets, 3, "copy of no preset: nothing added")
end

-- Deleting: never the last; the selected preset stays selected; when it's the
-- one deleted, the one before it (or the first).
do
    local tool = tool_with(1)
    h.check(not presets.delete(tool, 1), "delete the last: refused")
    h.equal(#tool.presets, 1, "delete the last: still there")

    tool = tool_with(4, 3)
    h.check(presets.delete(tool, 1), "delete before the selected")
    h.equal(names(tool), "p2 p3 p4", "deleted p1")
    h.equal(tool.selected_preset, 2, "selected p3, now at 2")

    tool = tool_with(4, 2)
    presets.delete(tool, 4)
    h.equal(tool.selected_preset, 2, "delete after the selected: unchanged")

    tool = tool_with(4, 3)
    presets.delete(tool, 3)
    h.equal(names(tool), "p1 p2 p4", "deleted the selected p3")
    h.equal(tool.selected_preset, 2, "the selected deleted: the one before it (p2)")

    tool = tool_with(3, 1)
    presets.delete(tool, 1)
    h.equal(tool.selected_preset, 1, "the selected first deleted: the (new) first")
    h.equal(tool.presets[1].name, "p2", "the new first")

    h.check(not presets.delete(tool, 7), "delete no preset: refused")
end

-- The selected preset.
h.equal(presets.selected(tool_with(3, 2)).name, "p2", "selected: p2")
do
    local tool = tool_with(3, 1)
    h.check(presets.select(tool, 3), "select 3")
    h.equal(tool.selected_preset, 3, "selected 3")
    h.check(not presets.select(tool, 4), "select no preset: refused")
    h.equal(tool.selected_preset, 3, "still 3")
end

-- Moving: the selection stays on its preset.
do
    local tool = tool_with(4, 2)
    h.check(presets.move(tool, 2, 1), "move p2 down")
    h.equal(names(tool), "p1 p3 p2 p4", "p2 down")
    h.equal(tool.selected_preset, 3, "the selected p2 followed")
    h.check(presets.move(tool, 4, -1), "move p4 up")
    h.equal(names(tool), "p1 p3 p4 p2", "p4 up, over the selected p2")
    h.equal(tool.selected_preset, 4, "p2 moved down by it")
    h.check(presets.move(tool, 1, 1), "move p1 down")
    h.equal(tool.selected_preset, 4, "the others: selection unchanged")
    h.check(not presets.move(tool, 1, -1), "the first up: refused")
    h.check(not presets.move(tool, 4, 1), "the last down: refused")
    h.check(not presets.move(tool, 9, 1), "no such preset: refused")
    h.equal(names(tool), "p3 p1 p4 p2", "refused moves change nothing")
end

-- Renaming: trimmed, never empty.
do
    local tool = tool_with(2)
    h.check(presets.rename(tool, 2, "  Rainbow road "), "rename")
    h.equal(tool.presets[2].name, "Rainbow road", "trimmed")
    h.check(not presets.rename(tool, 2, "   "), "blank: refused")
    h.check(not presets.rename(tool, 2, nil), "nil: refused")
    h.check(not presets.rename(tool, 5, "x"), "no such preset: refused")
    h.equal(tool.presets[2].name, "Rainbow road", "unchanged")
end

-- Modes: kept through copies, exports and imports; unknown ones (1.2's "vote") become "nearest".
do
    h.equal(presets.new("a", {}, "left").mode, "left", "new: a known mode")
    h.equal(presets.new("a", {}, "vote").mode, "nearest", "new: 1.2's vote -> nearest")
    local tool = presets.new_tool()
    tool.presets[1].mode = "right"
    h.equal(tool.presets[presets.copy(tool, 1)].mode, "right", "copy keeps the mode")
    h.equal(presets.to_exchange(tool.presets[1]).mode, "right", "export keeps the mode")
    h.equal(presets.from_exchange({ name = "x", tiles = {}, mode = "left" }, exists).mode, "left", "import keeps the mode")
    h.equal(presets.from_exchange({ name = "x", tiles = {} }, exists).mode, "nearest", "import without a mode: nearest")
    tool.presets[1].mode = "bogus"
    presets.repair(tool)
    h.equal(tool.presets[1].mode, "nearest", "repair: an unknown mode -> nearest")
    tool.presets[1].mode = "left"
    presets.repair(tool)
    h.equal(tool.presets[1].mode, "left", "repair: a known mode stays")
end

-- Repairing a tool from an older version or a broken save.
do
    local tool = { presets = {}, selected_preset = 4, opened_preset = 2 }
    presets.repair(tool)
    h.equal(#tool.presets, 1, "repair: no presets -> one")
    h.equal(tool.selected_preset, 1, "repair: selected out of range -> 1")
    h.equal(tool.opened_preset, nil, "repair: 1.2's open preset dropped")
    tool = tool_with(2, 2)
    tool.opened_preset = 2
    tool.presets[2].tiles = nil
    tool.presets[2].mode = nil
    presets.repair(tool)
    h.equal(type(tool.presets[2].tiles), "table", "repair: tiles -> {}")
    h.equal(tool.presets[2].mode, "nearest", "repair: mode")
    h.equal(tool.selected_preset, 2, "repair: a valid selection stays")
    h.equal(tool.opened_preset, nil, "repair: 1.2's open preset dropped (a valid one too)")
end

-- The tiles a selection can use: existing tiles, at valid offsets.
do
    local tiles, any = presets.usable_tiles({ [1] = "concrete", [2] = "gone-mod-tile", [0] = "concrete", [11] = "concrete", [-10] = "stone-path" }, exists)
    h.equal(h.count(tiles), 2, "usable: 2 of 5")
    h.equal(tiles[1], "concrete", "usable: +1")
    h.equal(tiles[-10], "stone-path", "usable: -10")
    h.check(any, "usable: some")
    local _, none = presets.usable_tiles({ [1] = "gone-mod-tile" }, exists)
    h.check(not none, "usable: none")
    local _, empty = presets.usable_tiles({}, exists)
    h.check(not empty, "usable: an empty preset has none")
end

-- Offsets.
for _, d in ipairs({ -10, -1, 1, 10 }) do h.check(presets.valid_offset(d), "valid offset " .. d) end
for _, d in ipairs({ 0, -11, 11, 1.5, "1" }) do h.check(not presets.valid_offset(d), "invalid offset " .. tostring(d)) end

-- Exchange strings' contents: what goes out, and back in. JSON turns the
-- offsets into strings (an object) or array indices; both come back.
local function as_json(t)
    local tiles = {}
    for d, name in pairs(t.tiles) do tiles[tostring(d)] = name end
    return { name = t.name, tiles = tiles, mode = t.mode }
end
do
    local preset = presets.new("Rainbow", { [-10] = "concrete", [-1] = "stone-path", [3] = "refined-concrete", [10] = "concrete" })
    local out = presets.to_exchange(preset)
    h.equal(out.name, "Rainbow", "export: name")
    h.equal(out.tiles[-10], "concrete", "export: tiles")
    h.check(out.tiles ~= preset.tiles, "export: a copy of the tiles")

    local back, problem, dropped = presets.from_exchange(as_json(out), exists)
    h.check(back ~= nil and problem == nil, "import: ok")
    h.equal(back.name, "Rainbow", "import: name")
    h.equal(dropped, 0, "import: nothing left out")
    -- (up to 1.2.5 every imported tile became "invalid")
    for d, name in pairs(preset.tiles) do h.equal(back.tiles[d], name, "import: the tile at " .. d) end
    h.equal(h.count(back.tiles), 4, "import: 4 tiles")
    h.equal(back.mode, "nearest", "import: mode")

    local arr = presets.from_exchange({ name = "a", tiles = { "concrete", "stone-path" } }, exists)
    h.equal(arr.tiles[1], "concrete", "import of an array: +1")
    h.equal(arr.tiles[2], "stone-path", "import of an array: +2")

    local some, _, n = presets.from_exchange({ name = "b", tiles = { ["1"] = "concrete", ["2"] = "nope", ["0"] = "concrete", ["12"] = "concrete", ["x"] = "concrete" } }, exists)
    h.equal(h.count(some.tiles), 1, "import: unknown tiles and bad offsets left out")
    h.equal(n, 4, "import: 4 left out")

    local none, why = presets.from_exchange("text", exists)
    h.check(none == nil and why == "not-a-table", "import of a non-table: not-a-table")
    none, why = presets.from_exchange({ tiles = {} }, exists)
    h.check(none == nil and why == "missing-fields", "import without a name: missing-fields")
    none, why = presets.from_exchange({ name = "x" }, exists)
    h.check(none == nil and why == "missing-fields", "import without tiles: missing-fields")
end

h.done("preset checks")
