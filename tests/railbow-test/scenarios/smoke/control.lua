-- A new player: their presets, the RailBow button, and the selection tool from
-- the shortcut and the custom input.
local flow = require("__railbow-test__/lib/flow")
local step, check, equal, dev = flow.step, flow.check, flow.equal, flow.dev

step("a new player has one empty preset, selected", function()
  local tool = flow.tool()
  check(tool, "player state")
  equal(#tool.presets, 1, "presets")
  equal(tool.presets[1].name, "Default", "name")
  equal(next(tool.presets[1].tiles), nil, "no tiles")
  equal(tool.selected_preset, 1, "selected")
end)

step("the RailBow button is in the top-left button bar", function()
  local button = flow.el("railbow_button")
  check(button, "button")
  equal(button.type, "sprite-button", "type")
end)

step("the shortcut puts the selection tool in the cursor", function(player)
  player.clear_cursor()
  dev("shortcut", flow.P)
  check(player.cursor_stack.valid_for_read, "something in the cursor")
  equal(player.cursor_stack.name, "railbow-selection-tool", "the tool")
end)

step("pressed again while holding it, the tool stays", function(player)
  dev("shortcut", flow.P)
  equal(player.cursor_stack.name, "railbow-selection-tool", "still the tool")
end)

step("the custom input does the same, replacing what was held", function(player)
  player.clear_cursor()
  player.cursor_stack.set_stack({ name = "iron-plate", count = 10 })
  dev("custom_input", flow.P)
  equal(player.cursor_stack.name, "railbow-selection-tool", "the tool")
  equal(player.get_main_inventory().get_item_count("iron-plate"), 10, "the plates went back to the inventory")
  player.clear_cursor()
end)

step("selecting with another item does nothing", function(player)
  flow.set_preset(flow.sides("concrete", "stone-path"))
  local rail = player.surface.create_entity { name = "straight-rail", position = { 41, 41 }, direction = 0, force = "player" }
  dev("select", flow.P, { rail }, "blueprint")
  equal(dev("queue_length"), 0, "nothing queued")
  rail.destroy()
end)

step("with the built-in presets, a new player gets them after Default", function()
  dev("builtin_presets", true)
  dev("player_removed", flow.P)
  dev("player_created", flow.P)
  dev("builtin_presets", false)
  local tool = flow.tool()
  local names = {}
  for i, p in ipairs(tool.presets) do names[i] = p.name end
  -- (no color-coding here: its rainbows are left out)
  equal(table.concat(names, ", "), "Default, Rainbow, Port and starboard, Hazard edges, Stone path", "presets")
  equal(tool.presets[2].tiles[-7], "purple-refined-concrete", "the rainbow's outermost")
  equal(tool.selected_preset, 1, "Default selected")
end)

flow.run("smoke")
