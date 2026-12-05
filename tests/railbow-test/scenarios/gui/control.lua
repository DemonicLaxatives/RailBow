-- The configuration window: opening and closing it, the preset bar (switch, new,
-- rename, copy, delete), the tile pickers (set, clear, copy and paste), export
-- and import, the preset manager (select, move, rename, copy, delete), and the
-- status line with its loading bar.
local flow = require("__railbow-test__/lib/flow")
local step, check, equal, dev, el = flow.step, flow.check, flow.equal, flow.dev, flow.el
local P = flow.P
local RIGHT, LEFT = defines.mouse_button_type.right, defines.mouse_button_type.left

local function names()
  local out = {}
  for i, p in ipairs(flow.tool().presets) do out[i] = p.name end
  return table.concat(out, ", ")
end
local function selected() return flow.tool().selected_preset end
local function tiles(i) return flow.tool().presets[i or selected()].tiles end
local function dropdown() return el("preset_dropdown") end
local function windows(player, name)
  local n = 0
  for _, child in pairs(player.gui.screen.children) do if child.name == name then n = n + 1 end end
  return n
end

step("the button opens the window", function(player)
  dev("click", P, "railbow_button")
  local window = player.gui.screen.railbow_window
  check(window, "window")
  equal(player.opened, window, "the window is what the player has open")
  local dd = dropdown()
  equal(#dd.items, 1, "one preset in the drop-down")
  equal(dd.items[1], "Default", "its name")
  equal(dd.selected_index, 1, "selected")
  equal(el("preset_delete").enabled, false, "delete: off for the last preset")
  for d = -10, 10 do
    if d ~= 0 then equal(el("tile_selector_" .. d).elem_value, nil, "empty picker at " .. d) end
  end
  equal(el("status_label").caption[1], "railbow-status.ready", "status: ready")
  equal(el("status_bar").visible, false, "no loading bar")
end)

step("the button again closes it", function(player)
  dev("click", P, "railbow_button")
  check(not player.gui.screen.railbow_window, "closed")
  dev("click", P, "railbow_button")
  check(player.gui.screen.railbow_window, "open again")
end)

step("+ adds an empty preset, selected", function()
  dev("click", P, "preset_new")
  equal(names(), "Default, Preset 2", "presets")
  equal(selected(), 2, "the new one selected")
  equal(dropdown().selected_index, 2, "the drop-down shows it")
  equal(#dropdown().items, 2, "both in the drop-down")
  equal(el("preset_delete").enabled, true, "delete: on")
end, 10)

local function pending()
  local n = 0
  for _ in pairs(dev("storage").railbow_translations or {}) do n = n + 1 end
  return n
end

step("the new preset's name is the player's translation", function()
  equal(pending(), 0, "the translation arrived")
  equal(flow.tool().presets[2].name, "Preset 2", "the (English) name")
end)

step("a name changed before its translation arrives stays", function()
  dev("click", P, "preset_new")
  check(pending() > 0, "waiting for the translation")
  dev("click", P, "preset_rename")
  dev("set_text", P, "preset_name", "Mine")
end, 10)

step("(the translation came, the name stayed)", function()
  equal(pending(), 0, "the translation arrived")
  equal(flow.tool().presets[3].name, "Mine", "still Mine")
  dev("click", P, "preset_delete")
  equal(names(), "Default, Preset 2", "back to two")
end)

step("picking tiles sets the selected preset's tiles", function()
  dev("set_elem", P, "tile_selector_-1", "concrete")
  dev("set_elem", P, "tile_selector_3", "stone-path")
  dev("set_elem", P, "tile_selector_-10", "refined-concrete")
  local t = tiles(2)
  equal(t[-1], "concrete", "-1")
  equal(t[3], "stone-path", "+3")
  equal(t[-10], "refined-concrete", "-10")
  equal(next(tiles(1)), nil, "the other preset unchanged")
end)

step("right click clears a picker", function()
  dev("click", P, "tile_selector_-10", RIGHT)
  -- (the game clears the picker too, and says so)
  dev("set_elem", P, "tile_selector_-10", nil)
  equal(tiles()[-10], nil, "cleared")
  equal(el("tile_selector_-10").elem_value, nil, "the picker shows it")
end)

step("the picker cleared without a right click keeps the tile", function()
  dev("set_elem", P, "tile_selector_3", nil)
  equal(tiles()[3], "stone-path", "kept")
  equal(el("tile_selector_3").elem_value, "stone-path", "the picker shows it again")
end)

step("shift + right click copies a tile, shift + left click pastes it", function()
  dev("click", P, "tile_selector_3", RIGHT, true)
  dev("set_elem", P, "tile_selector_3", nil) -- (the game clearing the picker, after the click)
  equal(flow.tool().copied_tile, "stone-path", "copied")
  equal(tiles()[3], "stone-path", "copying leaves it")
  equal(el("tile_selector_3").elem_value, "stone-path", "and the picker shows it")
  dev("set_elem", P, "tile_selector_-1", nil) -- (the game clearing the picker, before the click)
  dev("click", P, "tile_selector_-1", RIGHT, true)
  equal(flow.tool().copied_tile, "concrete", "copied, either order")
  equal(tiles()[-1], "concrete", "left")
  dev("click", P, "tile_selector_3", RIGHT, true)
  dev("click", P, "tile_selector_7", LEFT, true)
  equal(tiles()[7], "stone-path", "pasted at +7")
  equal(el("tile_selector_7").elem_value, "stone-path", "the picker shows it")
end)

step("a left click holding a deconstruction planner: remove tiles", function(player)
  player.cursor_stack.set_stack { name = "deconstruction-planner" }
  dev("click", P, "tile_selector_4", LEFT)
  equal(tiles()[4], "railbow-null-tile", "+4: the null tile")
  equal(el("tile_selector_4").elem_value, "railbow-null-tile", "the picker shows it")
  dev("click", P, "tile_selector_3", RIGHT)
  equal(tiles()[3], nil, "a right click still clears")
  player.clear_cursor()
  dev("click", P, "tile_selector_3", RIGHT, true)
  dev("click", P, "tile_selector_7", RIGHT, true)
  dev("click", P, "tile_selector_3", LEFT, true)
  dev("click", P, "tile_selector_4", RIGHT)
  equal(tiles()[3], "stone-path", "(back as it was: +3)")
  equal(tiles()[4], nil, "(+4)")
end)

step("the drop-down switches presets, and the pickers with it", function()
  dev("select_item", P, "preset_dropdown", 1)
  equal(selected(), 1, "selected 1")
  equal(el("tile_selector_3").elem_value, nil, "preset 1's (empty) tiles")
  dev("select_item", P, "preset_dropdown", 2)
  equal(selected(), 2, "selected 2")
  equal(el("tile_selector_3").elem_value, "stone-path", "preset 2's again")
end)

step("where sides meet: the mode drop-down sets the selected preset's mode", function()
  equal(el("preset_mode").selected_index, 1, "nearest rail at first")
  dev("select_item", P, "preset_mode", 3)
  equal(flow.tool().presets[2].mode, "right", "preset 2: right side first")
  equal(flow.tool().presets[1].mode, "nearest", "preset 1 unchanged")
  dev("select_item", P, "preset_dropdown", 1)
  equal(el("preset_mode").selected_index, 1, "preset 1's mode shown")
  dev("select_item", P, "preset_dropdown", 2)
  equal(el("preset_mode").selected_index, 3, "preset 2's again")
  dev("select_item", P, "preset_mode", 2)
  equal(flow.tool().presets[2].mode, "left", "left side first")
end)

step("the arrow swaps the sides", function()
  equal(el("tile_selector_3").elem_value, "stone-path", "right 3 before")
  dev("click", P, "tile_arrow")
  equal(flow.tool().presets[2].tiles[-3], "stone-path", "now left 3")
  equal(el("tile_selector_-3").elem_value, "stone-path", "the picker shows it")
  equal(el("tile_selector_3").elem_value, nil, "right 3 empty")
  equal(el("preset_mode").selected_index, 3, "left side first became right side first")
  dev("click", P, "tile_arrow")
  equal(el("tile_selector_3").elem_value, "stone-path", "and back")
  equal(el("preset_mode").selected_index, 2, "left side first again")
end)

step("the gear opens the settings window, and closes it", function()
  dev("click", P, "settings_button")
  check(el("railbow_settings_window"), "open")
  equal(el("settings_button").toggled, true, "the gear pressed")
  check(el("settings_cover_4"), "four cover slots")
  check(el("settings_instant_build"), "instant build (a development checkout)")
  dev("click", P, "settings_button")
  check(not el("railbow_settings_window"), "closed")
  equal(el("settings_button").toggled, false, "the gear up")
  dev("click", P, "settings_button")
  dev("click", P, "railbow_settings_window_close")
  equal(el("settings_button").toggled, false, "its close button: the gear up too")
end)

step("rename: a name field in place of the drop-down; Enter renames", function()
  dev("click", P, "preset_rename")
  check(not el("preset_dropdown"), "no drop-down while renaming")
  equal(el("preset_name").text, "Preset 2", "the name to edit")
  equal(el("preset_rename").toggled, true, "the button pressed")
  dev("set_text", P, "preset_name", "  Rainbow ")
  equal(flow.tool().presets[2].name, "Rainbow", "renamed (trimmed)")
  check(not el("preset_name"), "the field gone")
  equal(dropdown().items[2], "Rainbow", "the drop-down has it")
  equal(el("preset_rename").toggled, false, "the button up")
end)

step("rename: a blank name, or the button again, keeps the name", function()
  dev("click", P, "preset_rename")
  dev("set_text", P, "preset_name", "   ")
  equal(flow.tool().presets[2].name, "Rainbow", "blank: unchanged")
  dev("click", P, "preset_rename")
  dev("click", P, "preset_rename")
  check(el("preset_dropdown"), "the drop-down back")
  equal(flow.tool().presets[2].name, "Rainbow", "unchanged")
end)

step("copy adds a copy of the selected preset, selected", function()
  dev("click", P, "preset_copy")
  equal(names(), "Default, Rainbow, Rainbow - copy", "presets")
  equal(selected(), 3, "the copy selected")
  equal(tiles(3)[3], "stone-path", "its tiles")
  equal(el("tile_selector_7").elem_value, "stone-path", "shown")
end)

local exported
step("export shows the selected preset's exchange string", function(player)
  dev("select_item", P, "preset_dropdown", 2)
  dev("click", P, "preset_export")
  check(player.gui.screen.railbow_string_window, "export window")
  exported = el("export_string").text
  check(exported and #exported > 20, "a string")
  equal(el("preset_export").toggled, true, "the export button pressed")
  equal(player.opened, player.gui.screen.railbow_window, "the main window still the one open")
end)

step("the export follows the selection", function()
  dev("select_item", P, "preset_dropdown", 1)
  check(el("export_string").text ~= exported, "preset 1's string")
  dev("select_item", P, "preset_dropdown", 2)
  equal(el("export_string").text, exported, "preset 2's again")
end)

step("the export follows the preset's tiles", function()
  dev("set_elem", P, "tile_selector_10", "concrete")
  check(el("export_string").text ~= exported, "a tile picked: the string changed")
  dev("click", P, "tile_selector_10", RIGHT)
  dev("set_elem", P, "tile_selector_10", nil)
  equal(el("export_string").text, exported, "cleared: as before")
end)

step("export again closes it; import replaces it", function(player)
  dev("click", P, "preset_export")
  check(not player.gui.screen.railbow_string_window, "closed")
  equal(el("preset_export").toggled, false, "the button up")
  dev("click", P, "preset_export")
  dev("click", P, "preset_import")
  equal(windows(player, "railbow_string_window"), 1, "one window")
  check(el("import_string"), "the import box")
  equal(el("preset_import").toggled, true, "import pressed")
  equal(el("preset_export").toggled, false, "export up")
end)

step("import adds the preset in a string, tiles and all, selected", function(player)
  dev("type_text", P, "import_string", exported)
  dev("click", P, "import_confirm")
  check(not player.gui.screen.railbow_string_window, "closed after importing")
  equal(names(), "Default, Rainbow, Rainbow - copy, Rainbow", "presets")
  equal(selected(), 4, "the import selected")
  local t = tiles(4)
  -- (up to 1.2.5 every imported tile became "invalid")
  equal(t[-1], "concrete", "-1")
  equal(t[3], "stone-path", "+3")
  equal(t[7], "stone-path", "+7")
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  equal(n, 3, "3 tiles")
  equal(el("preset_import").toggled, false, "the button up")
end)

step("a string that doesn't import leaves the window open, adds nothing", function(player)
  dev("click", P, "preset_import")
  dev("type_text", P, "import_string", "not an exchange string")
  dev("click", P, "import_confirm")
  check(player.gui.screen.railbow_string_window, "still open")
  equal(el("import_string").text, "not an exchange string", "with the string")
  equal(#flow.tool().presets, 4, "nothing added")
end)

step("a 1.2.5 exchange string still imports", function()
  -- (made by 1.2.5's export: helpers.table_to_json of the preset table)
  local old = helpers.encode_string(helpers.table_to_json({ name = "old", mode = "vote",
    tiles = { [-2] = "concrete", [1] = "stone-path", [5] = "refined-concrete" } }))
  dev("type_text", P, "import_string", old)
  dev("click", P, "import_confirm")
  local p = flow.tool().presets[5]
  check(p, "imported")
  equal(p.name, "old", "name")
  equal(p.tiles[-2], "concrete", "-2")
  equal(p.tiles[1], "stone-path", "+1")
  equal(p.tiles[5], "refined-concrete", "+5")
  equal(p.mode, "nearest", "its mode (vote, gone) the default")
end)

step("unknown tiles in a string are left out", function()
  local s = helpers.encode_string(helpers.table_to_json({ name = "modded", tiles = { ["1"] = "concrete", ["2"] = "no-such-tile" } }))
  dev("click", P, "preset_import")
  dev("type_text", P, "import_string", s)
  dev("click", P, "import_confirm")
  local p = flow.tool().presets[6]
  check(p, "imported")
  equal(p.tiles[1], "concrete", "+1")
  equal(p.tiles[2], nil, "+2 left out")
end)

step("tiles nothing places in a string are left out, a preset's shown empty", function()
  local s = helpers.encode_string(helpers.table_to_json({ name = "coloured", tiles = { ["1"] = "concrete", ["2"] = "green-refined-concrete" } }))
  dev("click", P, "preset_import")
  dev("type_text", P, "import_string", s)
  dev("click", P, "import_confirm")
  local p = flow.tool().presets[7]
  equal(p.name, "coloured", "imported")
  equal(p.tiles[2], nil, "+2 left out")
  -- (a preset from before: the old built-in Port and starboard)
  local tool = flow.tool()
  p.tiles[2] = "green-refined-concrete"
  dev("set_tool", P, tool)
  equal(flow.el("tile_selector_2").elem_value, nil, "its picker empty")
  equal(flow.el("tile_selector_1").elem_value, "concrete", "the rest shown")
  -- (as the step before left it: "modded" last, selected)
  table.remove(tool.presets, 7)
  tool.selected_preset = 6
  dev("set_tool", P, tool)
end)

step("the decorative filters: a section per planet the game has, every decorative in one", function()
  dev("click", P, "decorative_filters_button")
  check(flow.el("railbow_decoratives_window"), "open")
  local shown = {}
  for _, location in pairs(prototypes.space_location) do
    local mgs = location.map_gen_settings
    local placed = mgs and mgs.autoplace_settings and mgs.autoplace_settings.decorative
    for name in pairs(placed and placed.settings or {}) do
      check(flow.el("decoratives_section_" .. location.name), "a section for " .. location.name)
      check(flow.el("decorative_" .. location.name .. "_" .. name), name .. " under " .. location.name)
      shown[name] = true
    end
  end
  for name in pairs(prototypes.decorative) do
    if not shown[name] then check(flow.el("decorative_other_" .. name), name .. " under Other") end
  end
  dev("click", P, "railbow_decoratives_window_close")
  equal(flow.el("railbow_decoratives_window"), nil, "closed")
end)

step("the preset manager lists the presets", function(player)
  dev("click", P, "preset_manager_button")
  check(player.gui.screen.railbow_preset_manager, "manager window")
  equal(el("preset_manager_button").toggled, true, "its button pressed")
  equal(el("preset_manager_label_1").caption, "Default", "row 1")
  equal(el("preset_manager_label_6").caption, "modded", "row 6")
  check(not el("preset_manager_label_7"), "6 rows")
  equal(el("preset_manager_label_6").style, "caption_label", "the selected one in bold")
  equal(el("preset_manager_up_1").enabled, false, "the first can't go up")
  equal(el("preset_manager_down_6").enabled, false, "the last can't go down")
end)

step("the manager: a name selects its preset", function()
  dev("click", P, "preset_manager_label_2")
  equal(selected(), 2, "selected 2")
  equal(dropdown().selected_index, 2, "the drop-down too")
  equal(el("preset_manager_label_2").style, "caption_label", "now in bold")
  equal(el("tile_selector_3").elem_value, "stone-path", "its tiles shown")
end)

step("the manager: the arrows move a preset; the selection follows it", function()
  dev("click", P, "preset_manager_up_2")
  equal(names(), "Rainbow, Default, Rainbow - copy, Rainbow, old, modded", "Rainbow up")
  equal(selected(), 1, "still Rainbow")
  equal(dropdown().items[1], "Rainbow", "the drop-down's order too")
  dev("click", P, "preset_manager_down_1")
  equal(names(), "Default, Rainbow, Rainbow - copy, Rainbow, old, modded", "and back")
  equal(selected(), 2, "still Rainbow")
end)

step("the manager: rename a row", function()
  dev("click", P, "preset_manager_rename_5")
  equal(el("preset_manager_name_5").text, "old", "a name field")
  dev("set_text", P, "preset_manager_name_5", "Old one")
  equal(flow.tool().presets[5].name, "Old one", "renamed")
  equal(el("preset_manager_label_5").caption, "Old one", "the label back")
  equal(dropdown().items[5], "Old one", "the drop-down has it")
  equal(selected(), 2, "the selection unchanged")
end)

step("the manager: the eye hides a preset from the drop-down", function()
  dev("click", P, "preset_manager_visible_3")
  equal(flow.tool().presets[3].hidden, true, "hidden")
  equal(table.concat(dropdown().items, ", "), "Default, Rainbow, Rainbow, Old one, modded", "gone from the drop-down")
  equal(dropdown().selected_index, 2, "the selection's place in it")
  dev("select_item", P, "preset_dropdown", 3)
  equal(selected(), 4, "the drop-down's third is preset 4")
  dev("click", P, "preset_manager_label_3")
  equal(selected(), 4, "a hidden name doesn't select")
  dev("click", P, "preset_manager_visible_4")
  equal(selected(), 2, "hiding the selected one selects the nearest shown one")
  dev("click", P, "preset_manager_visible_3")
  dev("click", P, "preset_manager_visible_4")
  equal(#dropdown().items, 6, "shown again")
end)

step("the manager: copy and delete a row", function()
  dev("click", P, "preset_manager_copy_5")
  equal(names(), "Default, Rainbow, Rainbow - copy, Rainbow, Old one, modded, Old one - copy", "copied")
  equal(selected(), 7, "the copy selected")
  dev("click", P, "preset_manager_delete_7")
  equal(#flow.tool().presets, 6, "deleted")
  equal(selected(), 6, "the one before it selected")
  dev("click", P, "preset_manager_delete_1")
  equal(names(), "Rainbow, Rainbow - copy, Rainbow, Old one, modded", "the first deleted")
  equal(selected(), 5, "\"modded\" still selected, now at 5")
  check(not el("preset_manager_label_6"), "5 rows")
  dev("click", P, "preset_manager_new")
  equal(#flow.tool().presets, 6, "+ under the list adds one")
  equal(selected(), 6, "selected")
end)

step("a right click on delete doesn't delete", function()
  dev("click", P, "preset_delete", RIGHT)
  equal(#flow.tool().presets, 6, "still 6")
end)

step("the last preset can't be deleted", function()
  for _ = 1, 5 do dev("click", P, "preset_delete") end
  equal(#flow.tool().presets, 1, "one left")
  equal(el("preset_delete").enabled, false, "the bar's delete off")
  equal(el("preset_manager_delete_1").enabled, false, "the manager's too")
  check(not dev("click", P, "preset_delete"), "can't be clicked")
  equal(#flow.tool().presets, 1, "still one")
end)

step("the manager's X closes just the manager", function(player)
  dev("click", P, "railbow_preset_manager_close")
  check(not player.gui.screen.railbow_preset_manager, "closed")
  check(player.gui.screen.railbow_window, "the main window stays")
  equal(el("preset_manager_button").toggled, false, "its button up")
end)

step("a tile from a removed mod shows as empty, and stays in the preset", function(player)
  dev("click", P, "railbow_button")
  local tool = flow.tool()
  tool.presets[1].tiles = { [1] = "concrete", [2] = "no-such-tile" }
  dev("set_tool", P, tool)
  dev("click", P, "railbow_button")
  check(player.gui.screen.railbow_window, "window")
  equal(el("tile_selector_1").elem_value, "concrete", "+1")
  equal(el("tile_selector_2").elem_value, nil, "+2 empty")
  dev("set_elem", P, "tile_selector_2", nil)
  equal(tiles(1)[2], "no-such-tile", "kept (the mod may come back)")
end)

-- Presets as blueprints: the selected one from the export window, all of them
-- as a book from the manager; the import button takes them back while held.
local function held(player) return player.cursor_stack.valid_for_read and player.cursor_stack or nil end
step("export as blueprint: the selected preset in the cursor, the rail carrying it", function(player)
  if not player.gui.screen.railbow_string_window then dev("click", P, "preset_export") end
  dev("click", P, "export_blueprint")
  local bp = held(player)
  check(bp and bp.is_blueprint, "a blueprint in the cursor")
  local preset = flow.tool().presets[selected()]
  equal(bp.label, preset.name, "labelled with the preset's name")
  local tag = bp.get_blueprint_entity_tag(1, "railbow")
  check(type(tag) == "table" and type(tag.preset) == "string", "the rail tagged with the exchange string")
  equal(bp.get_blueprint_entities()[1].name, "straight-rail", "a straight rail")
  check(#bp.get_blueprint_tiles() > 0, "and the preset's tiles")
end)

step("the blueprint built, rail and signal, gets the tiles it shows", function(player)
  local bp = held(player)
  local surface, dx = player.surface, 100
  flow.prepare_ground(surface, dx - 20, -20, dx + 20, 20)
  player.cheat_mode = true
  local built = {}
  for _, e in ipairs(bp.get_blueprint_entities()) do
    built[#built + 1] = surface.create_entity { name = e.name, position = { e.position.x + dx, e.position.y }, direction = e.direction, force = "player" }
  end
  equal(#built, 2, "a rail and a signal")
  equal(built[2] and built[2].type, "rail-signal", "the signal")
  check(built[2] and #built[2].get_connected_rails() > 0, "on the rail")
  dev("select", P, built)
end, "idle")

step("  (the same tiles)", function(player)
  local bp = held(player)
  local tiles = bp.get_blueprint_tiles()
  local same = 0
  for _, t in ipairs(tiles) do
    if player.surface.get_tile(t.position.x + 100, t.position.y).name == t.name then same = same + 1 end
  end
  equal(same, #tiles, "every tile as in the blueprint")
end)

step("import while holding it: added at once, selected", function(player)
  local n = #flow.tool().presets
  local source = flow.tool().presets[selected()]
  dev("click", P, "preset_import")
  equal(#flow.tool().presets, n + 1, "one added")
  equal(selected(), n + 1, "selected")
  local copy = flow.tool().presets[n + 1]
  equal(copy.name, source.name, "its name")
  equal(copy.tiles[1], source.tiles[1], "its tiles")
  equal(copy.mode, source.mode, "its mode")
  local w = player.gui.screen.railbow_string_window
  check(not (w and w.tags.mode == "import"), "no import window")
end)

step("the manager's book button: every preset in a book", function(player)
  if not player.gui.screen.railbow_preset_manager then dev("click", P, "preset_manager_button") end
  dev("click", P, "preset_manager_export_book")
  local book = held(player)
  check(book and book.is_blueprint_book, "a book in the cursor")
  equal(book.get_inventory(defines.inventory.item_main).get_item_count(), #flow.tool().presets, "a blueprint per preset")
end)

step("import while holding the book: every preset added", function(player)
  local n = #flow.tool().presets
  dev("click", P, "preset_import")
  equal(#flow.tool().presets, 2 * n, "all added")
  equal(flow.tool().presets[n + 1].name, flow.tool().presets[1].name, "in order")
  player.clear_cursor()
end)

step("import with nothing held: the import window, as before", function(player)
  dev("click", P, "preset_import")
  check(player.gui.screen.railbow_string_window and el("import_string"), "the import window")
  dev("click", P, "preset_import")
end)

-- The status line: a selection worked on slowly (work per tick 100: some 3 rails a tick).
local surface
step("while a selection is worked on: the loading bar", function(player)
  surface = player.surface
  flow.prepare_ground(surface, 20, 0, 40, 60)
  flow.set_preset(flow.sides("concrete", "stone-path"))
  dev("set_setting", "railbow-work-per-tick", 100)
  local rails = flow.straight_line(surface, 30, 2, 56)
  dev("select", P, rails)
  equal(el("status_label").caption[1], "railbow-status.working", "working")
  equal(el("status_bar").visible, true, "the bar shown")
end, 10)

step("the bar moves on", function()
  local value = el("status_bar").value
  check(value > 0 and value < 1, "part done: " .. value)
  equal(el("status_label").caption[1], "railbow-status.working", "still working")
  equal(tostring(el("status_label").caption[2]), tostring(math.floor(value * 100)), "the percentage")
end, "idle")

step("done: ready again", function()
  equal(el("status_label").caption[1], "railbow-status.ready", "ready")
  equal(el("status_bar").visible, false, "no bar")
  dev("set_setting", "railbow-work-per-tick", 4000)
end)

step("E closes the window, and the manager and export windows with it", function(player)
  dev("click", P, "preset_export")
  dev("click", P, "preset_manager_button")
  check(dev("close_opened", P), "closed what was open")
  check(not player.gui.screen.railbow_window, "window closed")
  check(not player.gui.screen.railbow_preset_manager, "manager closed")
  check(not player.gui.screen.railbow_string_window, "export window closed")
end)

step("the window's X closes it", function(player)
  dev("click", P, "railbow_button")
  dev("click", P, "railbow_window_close")
  check(not player.gui.screen.railbow_window, "closed")
end)

step("exchange hooks: a preset round-trips", function()
  local preset = flow.tool().presets[1]
  local back = dev("parse_preset", dev("encode_preset", preset))
  check(back, "the string parses")
  equal(back.name, preset.name, "name")
  equal(back.mode, preset.mode, "mode")
  for d, name in pairs(preset.tiles) do equal(back.tiles[d], name, "tile at " .. d) end
  for d in pairs(back.tiles) do check(preset.tiles[d], "no extra tile at " .. d) end
  equal(dev("parse_preset", "nonsense"), nil, "nonsense")
end)

flow.run("gui")
