-- The configuration window: opening and closing it, the preset list (add, open,
-- select, rename, copy, delete), the tile pickers (set, clear, copy and paste),
-- and exchange strings (export, import).
local flow = require("__railbow-test__/lib/flow")
local step, check, equal, dev, el = flow.step, flow.check, flow.equal, flow.dev, flow.el
local P = flow.P
local RIGHT, LEFT = defines.mouse_button_type.right, defines.mouse_button_type.left

local function preset_button(i) return { "preset_flow_" .. i, "preset_button" } end
local function preset_radio(i) return { "preset_flow_" .. i, "preset_selection" } end

step("the button opens the window", function(player)
  dev("click", P, "railbow_button")
  check(player.gui.screen.railbow_window, "window")
  equal(player.opened, player.gui.screen.railbow_window, "the window is what the player has open")
  check(el(preset_button(1)), "a row for the preset")
  equal(el(preset_radio(1)).state, true, "its radio button on (selected)")
  check(not el("tile_selection_frame"), "no preset open")
  equal(el("copy_preset_button").enabled, false, "copy: off while none is open")
  equal(el("export_preset_button").enabled, false, "export: off while none is open")
  equal(el("import_preset_button").enabled, true, "import: on")
end)

step("the button again closes it", function(player)
  dev("click", P, "railbow_button")
  check(not player.gui.screen.railbow_window, "closed")
  dev("click", P, "railbow_button")
  check(player.gui.screen.railbow_window, "open again")
end)

step("+ adds an empty preset", function()
  dev("click", P, "add_preset_button")
  local tool = flow.tool()
  equal(#tool.presets, 2, "presets")
  equal(tool.presets[2].name, "preset_2", "name")
  equal(el(preset_button(2)).caption, "preset_2", "its row")
  equal(tool.selected_preset, 1, "the selection stays")
end)

step("a preset's button opens it, and selects it", function()
  dev("click", P, preset_button(2))
  local tool = flow.tool()
  equal(tool.opened_preset, 2, "open")
  equal(tool.selected_preset, 2, "selected")
  equal(el(preset_radio(2)).state, true, "its radio on")
  equal(el(preset_radio(1)).state, false, "the other's off")
  check(el("tile_selection_frame"), "the tile pickers")
  equal(el("preset_name").text, "preset_2", "its name in the name field")
  equal(el("copy_preset_button").enabled, true, "copy: on")
  equal(el("export_preset_button").enabled, true, "export: on")
  for d = -10, 10 do
    if d ~= 0 then
      local picker = el("tile_selector_" .. d)
      check(picker, "a picker for offset " .. d)
      equal(picker.elem_value, nil, "empty at " .. d)
    end
  end
end)

step("picking tiles sets the open preset's tiles", function()
  dev("set_elem", P, "tile_selector_-1", "concrete")
  dev("set_elem", P, "tile_selector_3", "stone-path")
  dev("set_elem", P, "tile_selector_-10", "refined-concrete")
  local tiles = flow.tool().presets[2].tiles
  equal(tiles[-1], "concrete", "-1")
  equal(tiles[3], "stone-path", "+3")
  equal(tiles[-10], "refined-concrete", "-10")
  equal(next(flow.tool().presets[1].tiles), nil, "the other preset unchanged")
end)

step("clearing a picker clears the tile", function()
  dev("set_elem", P, "tile_selector_-10", nil)
  equal(flow.tool().presets[2].tiles[-10], nil, "cleared (the picker's own clearing)")
  dev("set_elem", P, "tile_selector_-10", "refined-concrete")
  dev("click", P, "tile_selector_-10", RIGHT)
  equal(flow.tool().presets[2].tiles[-10], nil, "cleared (right click)")
  equal(el("tile_selector_-10").elem_value, nil, "the picker shows it")
end)

step("shift + right click copies a tile, shift + left click pastes it", function(player)
  dev("click", P, "tile_selector_3", RIGHT, true)
  equal(flow.tool().copied_tile, "stone-path", "copied")
  equal(flow.tool().presets[2].tiles[3], "stone-path", "copying leaves it")
  dev("click", P, "tile_selector_7", LEFT, true)
  equal(flow.tool().presets[2].tiles[7], "stone-path", "pasted at +7")
  check(player.gui.screen.railbow_window, "the window is still there (redrawn)")
  equal(el("tile_selector_7").elem_value, "stone-path", "the picker shows it")
  equal(flow.tool().opened_preset, 2, "still open")
end)

step("the name field renames the preset on Enter", function()
  dev("set_text", P, "preset_name", "Rainbow")
  equal(flow.tool().presets[2].name, "Rainbow", "renamed")
  equal(el(preset_button(2)).caption, "Rainbow", "its button too")
end)

step("opening another preset shows its tiles", function()
  dev("click", P, preset_button(1))
  local tool = flow.tool()
  equal(tool.opened_preset, 1, "preset 1 open")
  equal(el(preset_button(2)).toggled, false, "preset 2's button off")
  equal(el("tile_selector_3").elem_value, nil, "preset 1's (empty) tiles shown")
  equal(el("preset_name").text, "default", "its name")
  dev("click", P, preset_button(2))
  equal(el("tile_selector_3").elem_value, "stone-path", "preset 2's again")
end)

step("the radio button selects without opening", function()
  dev("set_checked", P, preset_radio(1), true)
  local tool = flow.tool()
  equal(tool.selected_preset, 1, "selected 1")
  equal(tool.opened_preset, 2, "2 still open")
  equal(el(preset_radio(2)).state, false, "2's radio off")
end)

step("the open preset's button again closes it", function()
  dev("click", P, preset_button(2))
  equal(flow.tool().opened_preset, nil, "none open")
  check(not el("tile_selection_frame"), "no pickers")
  equal(el("copy_preset_button").enabled, false, "copy off")
  dev("click", P, preset_button(2))
end)

step("copy adds a copy of the open preset", function()
  dev("click", P, "copy_preset_button")
  local tool = flow.tool()
  equal(#tool.presets, 3, "presets")
  equal(tool.presets[3].name, "Rainbow - copy", "name")
  equal(tool.presets[3].tiles[3], "stone-path", "tiles")
  equal(el(preset_button(3)).caption, "Rainbow - copy", "its row")
end)

local exported
step("export shows the open preset's exchange string", function(player)
  dev("click", P, "export_preset_button")
  check(player.gui.screen.export_string_window, "export window")
  exported = el("export_string_input").text
  check(exported and #exported > 20, "a string")
end)

step("export again replaces the window (no error)", function(player)
  dev("click", P, "export_preset_button")
  local n = 0
  for _, child in pairs(player.gui.screen.children) do if child.name == "export_string_window" then n = n + 1 end end
  equal(n, 1, "one export window")
  equal(el("export_string_input").text, exported, "the same string")
  dev("click", P, { "export_string_window", "close_button" })
  check(not player.gui.screen.export_string_window, "closed by its X")
end)

step("import adds the preset in a string, tiles and all", function(player)
  dev("click", P, "import_preset_button")
  dev("click", P, "import_preset_button")
  check(player.gui.screen.import_string_window, "import window (opened twice, no error)")
  dev("type_text", P, "import_string_input", exported)
  dev("click", P, "import_string_button")
  check(not player.gui.screen.import_string_window, "closed after importing")
  local tool = flow.tool()
  equal(#tool.presets, 4, "presets")
  local p = tool.presets[4]
  equal(p.name, "Rainbow", "name")
  -- (up to 1.2.5 every imported tile became "invalid")
  equal(p.tiles[-1], "concrete", "-1")
  equal(p.tiles[3], "stone-path", "+3")
  equal(p.tiles[7], "stone-path", "+7")
  local n = 0
  for _ in pairs(p.tiles) do n = n + 1 end
  equal(n, 3, "3 tiles")
  equal(el(preset_button(4)).caption, "Rainbow", "its row")
end)

step("a string that doesn't import leaves the window open, adds nothing", function(player)
  dev("click", P, "import_preset_button")
  dev("type_text", P, "import_string_input", "not an exchange string")
  dev("click", P, "import_string_button")
  check(player.gui.screen.import_string_window, "still open")
  equal(el("import_string_input").text, "not an exchange string", "with the string")
  equal(#flow.tool().presets, 4, "nothing added")
  dev("click", P, { "import_string_window", "close_button" })
end)

step("a 1.2.5 exchange string still imports", function(player)
  -- (made by 1.2.5's export: helpers.table_to_json of the preset table)
  local old = helpers.encode_string(helpers.table_to_json({ name = "old", mode = "vote",
    tiles = { [-2] = "concrete", [1] = "stone-path", [5] = "refined-concrete" } }))
  dev("click", P, "import_preset_button")
  dev("type_text", P, "import_string_input", old)
  dev("click", P, "import_string_button")
  local p = flow.tool().presets[5]
  check(p, "imported")
  equal(p.name, "old", "name")
  equal(p.tiles[-2], "concrete", "-2")
  equal(p.tiles[1], "stone-path", "+1")
  equal(p.tiles[5], "refined-concrete", "+5")
end)

step("unknown tiles in a string are left out", function()
  local s = helpers.encode_string(helpers.table_to_json({ name = "modded", tiles = { ["1"] = "concrete", ["2"] = "no-such-tile" } }))
  dev("click", P, "import_preset_button")
  dev("type_text", P, "import_string_input", s)
  dev("click", P, "import_string_button")
  local p = flow.tool().presets[6]
  check(p, "imported")
  equal(p.tiles[1], "concrete", "+1")
  equal(p.tiles[2], nil, "+2 left out")
end)

step("delete removes the open preset; the selection follows", function()
  -- presets: default, Rainbow, Rainbow - copy, Rainbow, old, modded; select "old" (5), open 2
  -- (2 is open from before: open 1, then 2, as clicking an open preset's button closes it)
  dev("click", P, preset_button(1))
  dev("click", P, preset_button(2))
  dev("set_checked", P, preset_radio(5), true)
  equal(flow.tool().opened_preset, 2, "2 open")
  dev("click", P, "delete_preset_button")
  local tool = flow.tool()
  equal(#tool.presets, 5, "presets")
  equal(tool.presets[2].name, "Rainbow - copy", "preset 2 gone")
  equal(tool.selected_preset, 4, "\"old\" still selected, now at 4")
  equal(tool.opened_preset, nil, "none open")
  check(not el(preset_button(6)), "the list redrawn (5 rows)")
  equal(el(preset_radio(4)).state, true, "its radio on")
end)

step("the last preset can't be deleted", function()
  for _ = 1, 4 do
    dev("click", P, preset_button(1))
    dev("click", P, "delete_preset_button")
  end
  equal(#flow.tool().presets, 1, "one left")
  dev("click", P, preset_button(1))
  dev("click", P, "delete_preset_button")
  equal(#flow.tool().presets, 1, "still one")
  check(el("tile_selection_frame"), "still open")
end)

step("a tile from a removed mod shows as empty, no error", function(player)
  dev("click", P, "railbow_button")
  local tool = flow.tool()
  tool.presets[1].tiles = { [1] = "concrete", [2] = "no-such-tile" }
  tool.opened_preset = 1
  dev("set_tool", P, tool)
  dev("click", P, "railbow_button")
  check(player.gui.screen.railbow_window, "window")
  equal(el("tile_selector_1").elem_value, "concrete", "+1")
  equal(el("tile_selector_2").elem_value, nil, "+2 empty")
end)

step("E closes the window, and the export and import windows with it", function(player)
  dev("click", P, "export_preset_button")
  dev("click", P, "import_preset_button")
  player.opened = player.gui.screen.railbow_window
  check(dev("close_opened", P), "closed what was open")
  check(not player.gui.screen.railbow_window, "window closed")
  check(not player.gui.screen.export_string_window, "export window closed")
  check(not player.gui.screen.import_string_window, "import window closed")
end)

step("the window's X closes it", function(player)
  dev("click", P, "railbow_button")
  dev("click", P, { "railbow_window", "close_button" })
  check(not player.gui.screen.railbow_window, "closed")
end)

flow.run("gui")
