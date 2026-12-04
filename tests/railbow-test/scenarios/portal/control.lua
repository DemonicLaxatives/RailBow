-- Not a test: builds the mod portal's scenes (track, signals, a preset laid with
-- instant build) and takes a screenshot of each with the configuration window
-- open on its preset (portal-<name>.png). tests/look.sh portal runs it; the
-- pictures land in tests/look-output, to look at before they replace
-- mod-portal/images.
local flow = require("__railbow-test__/lib/flow")
local dev = flow.dev
local P = flow.P

local surface

--- Bare dirt, nothing on it, over an area (generated first: map generation
--- coming later would put trees back).
local function ground(x0, y0, x1, y1)
  surface.request_to_generate_chunks({ (x0 + x1) / 2, (y0 + y1) / 2 }, math.ceil(math.max(x1 - x0, y1 - y0) / 64) + 1)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = x0, x1 - 1 do for y = y0, y1 - 1 do tiles[#tiles + 1] = { name = "dirt-4", position = { x, y } } end end
  surface.set_tiles(tiles)
  surface.destroy_decoratives { area = { { x0, y0 }, { x1, y1 } } }
  for _, e in pairs(surface.find_entities_filtered { area = { { x0, y0 }, { x1, y1 } } }) do
    if e.type ~= "character" then e.destroy() end
  end
end

--- A line of straight rails, west-east, at y, from x0 to x1 (2 apart).
local function east_line(y, x0, x1)
  local rails = {}
  for x = x0, x1, 2 do
    rails[#rails + 1] = surface.create_entity { name = "straight-rail", position = { x, y }, direction = defines.direction.east, force = "player" }
  end
  return rails
end

--- Rails added to `rails` in turn, each connecting to the last, turning right
--- from north: each curve one step (of 16) clockwise, a straight rail keeping on,
--- as the direction out of the rail's far end says.
local function turn_east(rails, sequence)
  local taken = {}
  for _, r in ipairs(rails) do taken[r.unit_number] = true end
  local heading = defines.direction.north
  for _, name in ipairs(sequence) do
    local last = rails[#rails]
    local target = name:find("curved") and (heading + 1) % 16 or heading
    local function onward(r)
      for d = 0, 1 do
        if r.get_rail_end(d).location.direction == target then return true end
      end
      return false
    end
    local r = flow.extend(surface, last, name, taken, 8, onward)
    heading = target
    flow.check(r, name .. " after " .. last.name)
    taken[r.unit_number] = true
    rails[#rails + 1] = r
  end
  return rails
end

local function signal(rail, side, dirs) return flow.signal_beside(surface, rail, "rail-signal", side, dirs) end

local function with(list, ...)
  local out = { table.unpack(list) }
  for _, e in ipairs({ ... }) do out[#out + 1] = e end
  return out
end

--- Tiles in pairs of the given names, outward from the rail.
local function pairs_of(names)
  local t = {}
  for i, name in ipairs(names) do t[2 * i - 1], t[2 * i] = name, name end
  return t
end
local function side_tiles(left, right)
  local t = {}
  for d, name in pairs(left) do t[-d] = name end
  for d, name in pairs(right) do t[d] = name end
  return t
end
local function rc(colour) return colour .. "-refined-concrete" end

local PRESETS = {
  { name = "Rainbow", tiles = side_tiles(pairs_of { rc "green", rc "cyan", rc "blue", rc "purple" },
    pairs_of { rc "yellow", rc "orange", rc "red", rc "pink" }) },
  { name = "Flag", tiles = side_tiles(pairs_of { "refined-concrete", rc "blue", rc "blue", rc "blue" },
    pairs_of { "refined-concrete", rc "red", rc "red", rc "red" }) },
  { name = "Red and white", mode = "left", tiles = side_tiles(
    { rc "red", "refined-concrete", rc "red", "refined-concrete", rc "red", "refined-concrete" },
    { "refined-concrete", rc "red", "refined-concrete", rc "red", "refined-concrete", rc "red" }) },
  { name = "Stone path", tiles = side_tiles({ "stone-path", "stone-path", "concrete" }, { "stone-path", "stone-path", "concrete" }) },
}

--- Where to look so that the selection's middle is in the middle of what the
--- window (the top 380 pixels) leaves.
local function view_of(selection, zoom)
  local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
  for _, e in ipairs(selection) do
    local p = e.position
    x0, y0, x1, y1 = math.min(x0, p.x), math.min(y0, p.y), math.max(x1, p.x), math.max(y1, p.y)
  end
  return { (x0 + x1) / 2, (y0 + y1) / 2 - 190 / (32 * zoom) }
end

--- Each scene: its preset, what to select (signals facing south on the east of
--- a north-south rail, for trains going north), and the zoom.
local SCENES = {
  { name = "rainbow-straight", preset = 1, build = function()
    ground(-40, -30, 40, 20)
    local rails = east_line(1, -25, 25)
    return with(rails, signal(rails[10], -1, { 12 })), 1
  end },
  { name = "rainbow-curve", preset = 1, build = function()
    ground(160, -40, 260, 40)
    local rails = flow.straight_line(surface, 191, 7, 13)
    table.sort(rails, function(a, b) return a.position.y > b.position.y end)
    turn_east(rails, { "curved-rail-a", "curved-rail-b", "curved-rail-b", "curved-rail-a",
      "straight-rail", "straight-rail", "straight-rail", "straight-rail", "straight-rail" })
    return with(rails, signal(rails[2], 1, { 8 })), 0.8
  end },
  { name = "flag-crossing", preset = 2, build = function()
    ground(360, -40, 440, 40)
    local ns = flow.straight_line(surface, 401, -19, 21)
    local ew = east_line(1, 381, 421)
    return with(with(ns, signal(ns[4], 1, { 8 })), table.unpack(with(ew, signal(ew[3], -1, { 4 })))), 1
  end },
  { name = "red-white-crossing", preset = 3, build = function()
    ground(560, -40, 640, 40)
    local ns = flow.straight_line(surface, 601, -19, 21)
    local ew = east_line(1, 581, 621)
    return with(with(ns, signal(ns[4], 1, { 8 })), table.unpack(with(ew, signal(ew[3], -1, { 4 })))), 1
  end },
  { name = "stone-paths", preset = 4, build = function()
    ground(760, -40, 860, 40)
    local a = flow.straight_line(surface, 791, -19, 21)
    local b = flow.straight_line(surface, 821, -19, 21)
    local c = east_line(5, 771, 841)
    return with(with(a, table.unpack(b)), table.unpack(c)), 1
  end },
}

local scene, phase, wait_until, view, zoom = 0, "next", 30, nil, 1

script.on_event(defines.events.on_tick, function(e)
  local player = game.get_player(P)
  if not player or e.tick < wait_until then return end
  if phase == "next" then
    if e.tick == wait_until and scene == 0 then
      surface = player.surface
      surface.always_day = true
      surface.show_clouds = false
      player.cheat_mode = true
      -- (only RailBow's window in the pictures)
      for _, part in ipairs { "alert_gui", "controller_gui", "minimap", "research_info", "side_menu", "tool_bar",
        "quickbar", "shortcut_bar", "crafting_queue", "surface_list", "hotkey_suggestions" } do
        player.game_view_settings["show_" .. part] = false
      end
      local tool = flow.tool()
      tool.presets = {}
      for i, p in ipairs(PRESETS) do tool.presets[i] = { name = p.name, tiles = p.tiles, mode = p.mode or "nearest" } end
      dev("set_tool", P, tool)
    end
    scene = scene + 1
    local s = SCENES[scene]
    if not s then
      helpers.write_file("look-done", "")
      phase = "done"
      return
    end
    local tool = flow.tool()
    tool.selected_preset = s.preset
    dev("set_tool", P, tool)
    local ok, selection, scene_zoom = pcall(s.build)
    if not ok then
      helpers.write_file("look-error", s.name .. ": " .. tostring(selection))
      phase = "done"
      return
    end
    zoom = scene_zoom
    view = view_of(selection, zoom)
    player.teleport({ view[1], view[2] - 40 }) -- (out of the picture)
    dev("select", P, selection)
    phase = "laying"
  elseif phase == "laying" then
    if dev("queue_length") > 0 then return end
    dev("click", P, "railbow_button")
    phase = "shoot"
    -- (instant build raises dust: let it settle)
    wait_until = e.tick + 120
  elseif phase == "shoot" then
    game.take_screenshot { player = player, position = view, zoom = zoom, show_gui = true,
      path = "portal-" .. SCENES[scene].name .. ".png", resolution = { 1920, 1080 } }
    game.set_wait_for_screenshots_to_finish()
    phase = "close"
    -- (the picture is drawn a few ticks later, with the GUI as it is then)
    wait_until = e.tick + 60
  elseif phase == "close" then
    dev("click", P, "railbow_window_close")
    phase = "next"
    wait_until = e.tick + 5
  end
end)
