-- The portal scene recorder, for a normal game with this mod on (see
-- docs/DEVELOPMENT.md, Portal pictures):
--   /freeze-world        keep the ground around the view, before RailBow; record selections
--   /reset-world         put the kept ground back, forget the selections
--   /record-shot <name>  the scene (what you see) to script-output/railbow-scenes
-- The headless scenarios don't use it (apart from the `scene` test, through
-- the railbow-scenes interface).
local scene = require("__railbow-test__/lib/scene")

---@diagnostic disable-next-line: param-type-mismatch
local function dev(fn, ...) return remote.call("railbow-dev", fn, ...) end

local MARGIN = 16
local WINDOWS = { "railbow_window", "railbow_preset_manager", "railbow_string_window", "railbow_settings_window", "railbow_clear_window" }
local HUD = { "alert_gui", "controller_gui", "minimap", "research_info", "side_menu", "tool_bar", "quickbar",
  "shortcut_bar", "crafting_queue", "surface_list", "hotkey_suggestions", "pins_gui", "entity_tooltip" }

--- @return {surface: uint, area: BoundingBox, selections: table[], tiles_after: table[]}|nil
local function recording(player_index)
  storage.recording = storage.recording or {}
  return storage.recording[player_index]
end

local function view(player)
  return scene.view_area(player.position, player.zoom, player.display_resolution)
end

--- @return string|nil  # why not
local function freeze(player_index)
  local player = game.get_player(player_index) --[[@as LuaPlayer]]
  if player.render_mode == defines.render_mode.chart then
    return "Zoom in to the world first: the map view would freeze far too much"
  end
  local v = view(player)
  local w, h = v.right_bottom.x - v.left_top.x, v.right_bottom.y - v.left_top.y
  local area = scene.grow(v, {}, math.max(w, h))
  scene.freeze(player.surface, area)
  storage.recording = storage.recording or {}
  storage.recording[player_index] = { surface = player.surface.index, area = area, selections = {}, tiles_after = {} }
end

local function reset(player_index)
  local r = recording(player_index)
  if not r then return "Nothing frozen: /freeze-world first" end
  local frozen = game.get_surface("railbow-frozen")
  if not frozen then return "The frozen copy is gone: /freeze-world again" end
  scene.restore(frozen, game.surfaces[r.surface], r.area)
  r.selections, r.tiles_after = {}, {}
end

--- @return string|nil  # why it wasn't recorded
local function record_selection(player_index, entities, alt)
  local r = recording(player_index)
  if not r then return "Not recording RailBow selections: /freeze-world first" end
  local tool = dev("tool", player_index)
  local list = {}
  for _, e in ipairs(entities) do
    if e.valid then list[#list + 1] = { name = e.name, position = e.position, direction = e.direction } end
  end
  r.selections[#r.selections + 1] = { entities = list, alt = alt or false,
    preset = dev("encode_preset", tool.presets[tool.selected_preset]), cover_tiles = tool.cover_tiles }
end

local function hide_hud(player)
  local saved = {}
  for _, part in ipairs(HUD) do
    saved[part] = player.game_view_settings["show_" .. part]
    player.game_view_settings["show_" .. part] = false
  end
  storage.restore_hud = { player = player.index, tick = game.tick + 60, saved = saved }
end

--- @return {error: string|nil, warnings: string[]}
local function record_shot(player_index, name)
  local player = game.get_player(player_index) --[[@as LuaPlayer]]
  local r = recording(player_index)
  if not r then return { error = "Nothing frozen: /freeze-world first", warnings = {} } end
  if type(name) ~= "string" or not name:match("^[%w_-]+$") then
    return { error = "Name the scene: letters, digits, - and _ only", warnings = {} }
  end
  if player.render_mode == defines.render_mode.chart then
    return { error = "Zoom in to the world: the map view can't be a picture", warnings = {} }
  end
  if player.surface.index ~= r.surface then return { error = "Not on the frozen surface", warnings = {} } end
  local picture = view(player)
  if not scene.inside(picture, r.area) then
    return { error = "The picture reaches past the frozen area: move closer, or /freeze-world here", warnings = {} }
  end
  local surface = game.surfaces[r.surface]
  local warnings, positions = {}, {}
  for _, s in ipairs(r.selections) do
    for _, e in ipairs(s.entities) do
      positions[#positions + 1] = e.position
      if not surface.find_entity(e.name, e.position) then
        warnings[#warnings + 1] = e.name .. " at " .. e.position.x .. ", " .. e.position.y .. " is gone: it won't be selected"
      end
    end
  end
  local area = scene.clip(scene.grow(picture, positions, MARGIN), r.area)
  local part = scene.capture(game.get_surface("railbow-frozen") --[[@as LuaSurface]], surface, area, player.force --[[@as LuaForce]])
  local tool = dev("tool", player_index)
  local list = {}
  for i, p in ipairs(tool.presets) do list[i] = { string = dev("encode_preset", p), hidden = p.hidden } end
  local windows = {}
  for _, window in ipairs(WINDOWS) do
    local frame = player.gui.screen[window]
    if frame then windows[#windows + 1] = { name = window, location = frame.location, mode = frame.tags.mode } end
  end
  local s = {
    name = name, planet = surface.planet and surface.planet.name, resolution = player.display_resolution, scale = player.display_scale, daytime = surface.daytime,
    camera = { position = player.position, zoom = player.zoom }, area = area,
    tiles = part.tiles, natural = part.natural, blueprint = part.blueprint,
    selections = r.selections, tiles_after = r.tiles_after,
    presets = { selected = tool.selected_preset, list = list }, cover_tiles = tool.cover_tiles, windows = windows,
    mods = script.active_mods,
  }
  storage.last_scene = s
  helpers.write_file("railbow-scenes/" .. name .. ".lua", scene.serialise(s))
  helpers.write_file("railbow-scenes/" .. name .. ".json", helpers.table_to_json { scale = s.scale, mods = s.mods })
  hide_hud(player)
  pcall(game.take_screenshot, { player = player, position = player.position, zoom = player.zoom,
    resolution = { player.display_resolution.width, player.display_resolution.height }, show_gui = true,
    path = "railbow-scenes/" .. name .. ".png" })
  return { warnings = warnings }
end

remote.add_interface("railbow-scenes", {
  freeze = freeze,
  reset = reset,
  record_selection = record_selection,
  record_shot = record_shot,
  last_scene = function() return storage.last_scene end,
})

local function on_selected(e, alt)
  if e.item ~= "railbow-selection-tool" then return end
  local r = recording(e.player_index)
  local problem = r and e.surface.index ~= r.surface and "Not recorded: not on the frozen surface"
    or record_selection(e.player_index, e.entities, alt)
  if problem then game.get_player(e.player_index).print(problem) end
end
script.on_event(defines.events.on_player_selected_area, function(e) on_selected(e, false) end)
script.on_event(defines.events.on_player_alt_selected_area, function(e) on_selected(e, true) end)

local function on_tile(e, player_index)
  local r = player_index and recording(player_index)
  if not r or e.surface_index ~= r.surface then return end
  for _, t in ipairs(e.tiles) do r.tiles_after[#r.tiles_after + 1] = { name = e.tile.name, position = t.position } end
end
-- (only by hand: robots building RailBow's ghosts would record its tiles)
script.on_event(defines.events.on_player_built_tile, function(e) on_tile(e, e.player_index) end)
script.on_event(defines.events.on_undo_applied, function(e)
  if not recording(e.player_index) then return end
  for _, action in pairs(e.actions) do
    if action.tags and action.tags.railbow_build then
      game.get_player(e.player_index).print("Undoing a RailBow selection isn't recorded: /reset-world and select again")
      return
    end
  end
end)

script.on_event(defines.events.on_tick, function(e)
  local restore = storage.restore_hud
  if not restore or e.tick < restore.tick then return end
  storage.restore_hud = nil
  local player = game.get_player(restore.player)
  if not player then return end
  for part, shown in pairs(restore.saved) do player.game_view_settings["show_" .. part] = shown end
end)

local function command(name, help, fn)
  commands.add_command(name, help, function(cmd)
    local player = game.get_player(cmd.player_index or 0)
    if not player then return end
    for _, line in ipairs(fn(player, cmd.parameter)) do player.print(line) end
  end)
end
command("freeze-world", "Portal scenes: keep the ground around the view, before RailBow, and record selections.", function(player)
  local problem = freeze(player.index)
  if problem then return { problem } end
  local a = recording(player.index).area
  return { ("Frozen %d×%d tiles; RailBow selections are recorded."):format(a.right_bottom.x - a.left_top.x, a.right_bottom.y - a.left_top.y) }
end)
command("reset-world", "Portal scenes: put the frozen ground back and forget the selections.", function(player)
  return { reset(player.index) or "Back to the frozen world." }
end)
command("record-shot", "Portal scenes: /record-shot <name> records what you see as a scene.", function(player, name)
  local result = record_shot(player.index, name)
  if result.error then return { result.error } end
  local lines = { "Scene " .. name .. " recorded (script-output/railbow-scenes)." }
  for _, w in ipairs(result.warnings) do lines[#lines + 1] = w end
  return lines
end)
