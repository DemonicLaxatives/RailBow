-- Not a test: opens RailBow's windows with a few presets and takes a screenshot
-- (script-output/railbow-look.png in the run's write folder), to look at the GUI
-- without playing. tests/look.sh runs it in the game's window (screenshots need
-- graphics, which --test-scenario doesn't have) and closes the game afterwards.
local flow = require("__railbow-test__/lib/flow")
local dev = flow.dev
local P = flow.P

local function set_up(player)
  player.surface.always_day = true
  local tool = flow.tool()
  tool.presets = {
    { name = "Rainbow", mode = "vote", tiles = { [-3] = "refined-concrete", [-2] = "concrete", [-1] = "stone-path", [1] = "stone-path", [2] = "concrete", [3] = "refined-concrete" } },
    { name = "Concrete both sides", mode = "vote", tiles = { [-2] = "concrete", [-1] = "concrete", [1] = "concrete", [2] = "concrete" } },
    { name = "Stone path", mode = "vote", tiles = { [1] = "stone-path" } },
  }
  tool.selected_preset = 1
  dev("set_tool", P, tool)
  dev("click", P, "railbow_button")
  dev("click", P, "preset_manager_button")
  dev("click", P, "preset_export")
end

script.on_event(defines.events.on_tick, function(e)
  local player = game.get_player(P)
  if not player then return end
  if e.tick == 30 then
    set_up(player)
  elseif e.tick == 60 then
    game.take_screenshot { player = player, show_gui = true, path = "railbow-look.png", resolution = { 1920, 1080 } }
    game.set_wait_for_screenshots_to_finish()
  end
end)
