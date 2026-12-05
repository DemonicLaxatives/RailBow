-- Not a test: makes the mod portal's pictures from the recorded scenes
-- (tests/railbow-test/scenes, recorded with /record-shot; see
-- docs/DEVELOPMENT.md, Portal pictures). Each scene's world is rebuilt, its
-- RailBow selections replayed with the current mod, its windows opened where
-- they were, and the picture taken (<name>.png). tests/look.sh portal
-- runs it, once per UI scale and set of mods, naming the scenes for the run in
-- scenes/run.lua.
local flow = require("__railbow-test__/lib/flow")
local scene = require("__railbow-test__/lib/scene")
local dev = flow.dev
local P = flow.P

local ok, names = pcall(require, "__railbow-test__/scenes/run")
if not ok then names = require("__railbow-test__/scenes/list") end
-- (require only works while this file loads)
local scenes = {}
for i, name in ipairs(names) do scenes[i] = require("__railbow-test__/scenes/" .. name) end

local HUD = { "alert_gui", "controller_gui", "minimap", "research_info", "side_menu", "tool_bar", "quickbar",
  "shortcut_bar", "crafting_queue", "surface_list", "hotkey_suggestions", "pins_gui", "entity_tooltip" }
--- The button that opens each window (the string window: by its mode).
local OPENERS = {
  railbow_preset_manager = "preset_manager_button",
  railbow_settings_window = "settings_button",
  railbow_clear_window = "clear_filters_button",
}

local index, phase, wait_until, selection = 0, "next", 30, 0
--- The scene being made (see the recorder, control.lua).
--- @type table
local s = {}

local function fail(message)
  helpers.write_file("look-error", (s and s.name or "") .. ": " .. message)
  phase = "done"
end

local function set_presets()
  local tool = flow.tool()
  tool.presets = {}
  for i, p in ipairs(s.presets.list) do
    local preset = dev("parse_preset", p.string)
    if not preset then return fail("preset " .. i .. " doesn't import") end
    preset.hidden = p.hidden
    tool.presets[i] = preset
  end
  tool.selected_preset = s.presets.selected
  tool.cover_tiles = s.cover_tiles
  dev("set_tool", P, tool)
end

--- Whether RailBow made `element` or something in it.
local function holds_railbow(element)
  if element.get_mod() == "RailBow" then return true end
  for _, child in pairs(element.children) do
    if holds_railbow(child) then return true end
  end
  return false
end

--- Other mods' buttons and windows hidden: only RailBow's GUI in the pictures.
local function hide_other_mods(element)
  for _, child in pairs(element.children) do
    if not holds_railbow(child) then child.visible = false
    elseif child.get_mod() ~= "RailBow" then hide_other_mods(child) end
  end
end

local function open_windows(player)
  local opened = {}
  for _, w in ipairs(s.windows) do opened[w.name] = w end
  if not opened.railbow_window then return end
  dev("click", P, "railbow_button")
  for _, w in ipairs(s.windows) do
    local button = OPENERS[w.name]
    if w.name == "railbow_string_window" then button = w.mode == "import" and "preset_import" or "preset_export" end
    if button then dev("click", P, button) end
  end
  for _, w in ipairs(s.windows) do
    local frame = player.gui.screen[w.name]
    if frame then frame.location = w.location end
  end
end

script.on_event(defines.events.on_tick, function(e)
  local player = game.get_player(P)
  if not player or e.tick < wait_until or phase == "done" then return end
  local surface = player.surface
  if phase == "next" then
    if index == 0 then
      player.cheat_mode = true
      surface.show_clouds = false
      for _, part in ipairs(HUD) do player.game_view_settings["show_" .. part] = false end
    end
    index = index + 1
    if not scenes[index] then
      helpers.write_file("look-done", "")
      phase = "done"
      return
    end
    s = scenes[index]
    if math.abs(player.display_scale - s.scale) > 0.01 then
      return fail("recorded at UI scale " .. s.scale .. ", the game runs at " .. player.display_scale)
    end
    -- (the planet's own light, and its ground under the floor where nothing was recorded)
    local planet = game.planets[s.planet or "nauvis"]
    if not planet then return fail("recorded on " .. s.planet .. ", which this game doesn't have") end
    surface = planet.surface or planet.create_surface()
    local a = s.area
    surface.request_to_generate_chunks({ (a.left_top.x + a.right_bottom.x) / 2, (a.left_top.y + a.right_bottom.y) / 2 },
      math.ceil(math.max(a.right_bottom.x - a.left_top.x, a.right_bottom.y - a.left_top.y) / 64) + 1)
    surface.force_generate_chunk_requests()
    local built, failed = pcall(scene.build, surface, s, a, player.force)
    if not built then return fail(tostring(failed)) end
    if failed > 0 then log("LOOK " .. s.name .. ": " .. failed .. " entities couldn't be built") end
    -- (out of the picture)
    player.teleport({ s.camera.position.x, a.left_top.y - 20 }, surface)
    selection, phase = 0, "select"
  elseif phase == "select" then
    if dev("queue_length") > 0 then return end
    selection = selection + 1
    local sel = s.selections[selection]
    if sel then
      local replayed, missing = pcall(scene.replay, surface, P, sel)
      if not replayed then return fail(tostring(missing)) end
      if missing > 0 then log("LOOK " .. s.name .. ": selection " .. selection .. ": " .. missing .. " entities not found") end
      return
    end
    if #s.tiles_after > 0 then surface.set_tiles(s.tiles_after, true, true, true, false) end
    set_presets()
    if phase == "done" then return end
    surface.freeze_daytime = true
    surface.daytime = s.daytime
    open_windows(player)
    for _, root in ipairs { player.gui.top, player.gui.left, player.gui.screen } do hide_other_mods(root) end
    phase = "shoot"
    -- (instant build raises dust: let it settle)
    wait_until = e.tick + 120
  elseif phase == "shoot" then
    game.take_screenshot { player = player, position = s.camera.position, zoom = s.camera.zoom, show_gui = true,
      path = s.name .. ".png", resolution = { s.resolution.width, s.resolution.height } }
    game.set_wait_for_screenshots_to_finish()
    phase = "close"
    -- (the picture is drawn a few ticks later, with the GUI as it is then)
    wait_until = e.tick + 60
  elseif phase == "close" then
    if player.gui.screen.railbow_window then dev("click", P, "railbow_window_close") end
    phase = "next"
    wait_until = e.tick + 5
  end
end)
