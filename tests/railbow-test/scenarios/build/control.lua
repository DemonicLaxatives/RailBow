-- Selections and what gets built: which side gets which tiles (from the signals),
-- instant build or tile ghosts, the queue, the work per tick, and the cases
-- that went wrong before (signals alone, rails removed meanwhile, a removed player).
--
-- Lines of straight rail, north-south, at x = X (rails at y = 1, 3, ..., 21): the
-- tiles laid span x = X-10 .. X+9 and y = 0 .. 21 (22 rows), so 220 a side.
local flow = require("__railbow-test__/lib/flow")
local step, check, equal, dev = flow.step, flow.check, flow.equal, flow.dev
local P = flow.P

local surface
local ROWS = 22
local function west(x, y0) y0 = y0 or 0 return { { x - 10, y0 }, { x, y0 + ROWS } } end
local function east(x, y0) y0 = y0 or 0 return { { x, y0 }, { x + 10, y0 + ROWS } } end
local function line(x, y0) y0 = y0 or 0 return flow.straight_line(surface, x, y0 + 1, y0 + 21) end
local function with(list, ...) local out = { table.unpack(list) } for _, e in ipairs({ ... }) do out[#out + 1] = e end return out end
local function set_global(name, value) dev("set_setting", name, value) end
-- The settings window (opened with the gear, and closed with the configuration window).
local function in_settings(fn)
  if not flow.el("railbow_window") then dev("click", P, "railbow_button") end
  if not flow.el("railbow_settings_window") then dev("click", P, "settings_button") end
  fn()
  dev("click", P, "railbow_window_close")
end

step("setup: open ground, cheat mode, a preset with a tile for each side", function(player)
  surface = player.surface
  flow.prepare_ground(surface, -40, -120, 200, 60)
  player.teleport({ -35, -115 })
  player.cheat_mode = true
  flow.set_preset(flow.sides("concrete", "stone-path"))
end)

step("one way (a signal on the east, for trains going north): the negative offsets on the left (west)", function()
  local rails = line(1)
  local signal = flow.signal_beside(surface, rails[4], "rail-signal", 1)
  check(signal, "signal")
  dev("select", P, with(rails, signal))
  equal(dev("queue_length"), 1, "queued")
end, "idle")

step("  (built instantly: tiles set)", function()
  equal(flow.tile_counts(surface, west(1))["concrete"], 220, "west: all concrete")
  equal(flow.tile_counts(surface, east(1))["stone-path"], 220, "east: all stone path")
  equal(surface.count_entities_filtered { area = { { -10, 0 }, { 12, 22 } }, type = "tile-ghost" }, 0, "no ghosts")
end)

step("no signals (both ways): the positive offsets on both sides", function()
  dev("select", P, line(31))
end, "idle")

step("  (stone path both sides)", function()
  equal(flow.tile_counts(surface, west(31))["stone-path"], 220, "west")
  equal(flow.tile_counts(surface, east(31))["stone-path"], 220, "east")
end)

step("a signal on the west (trains going south): the sides swap", function()
  local rails = line(61)
  dev("select", P, with(rails, flow.signal_beside(surface, rails[4], "rail-signal", -1)))
end, "idle")

step("  (concrete east)", function()
  equal(flow.tile_counts(surface, west(61))["stone-path"], 220, "west")
  equal(flow.tile_counts(surface, east(61))["concrete"], 220, "east")
end)

step("chain signals count too", function()
  local rails = line(91)
  local signal = flow.signal_beside(surface, rails[4], "rail-chain-signal", 1)
  check(signal, "chain signal")
  dev("select", P, with(rails, signal))
end, "idle")

step("  (concrete west)", function()
  equal(flow.tile_counts(surface, west(91))["concrete"], 220, "west")
end)

step("only the signals in the selection count", function()
  local rails = line(121)
  flow.signal_beside(surface, rails[4], "rail-signal", 1)
  dev("select", P, rails)
end, "idle")

step("  (both ways: stone path both sides)", function()
  equal(flow.tile_counts(surface, west(121))["stone-path"], 220, "west")
end)

step("a gap in the preset is a gap on the ground", function()
  flow.set_preset({ [-1] = "concrete", [-3] = "concrete", [2] = "stone-path" })
  local rails = line(151)
  dev("select", P, with(rails, flow.signal_beside(surface, rails[4], "rail-signal", 1)))
end, "idle")

step("  (one column each for -1, -3 (west) and +2 (east), nothing between)", function()
  local function column(x) return flow.tile_counts(surface, { { x, 0 }, { x + 1, ROWS } }) end
  equal(column(150)["concrete"], ROWS, "-1: the column west of the rail's middle")
  equal(next(column(149)), "grass-1", "-2 not set: grass")
  equal(column(148)["concrete"], ROWS, "-3")
  equal(next(column(147)), "grass-1", "-4 not set: grass (the band ends)")
  equal(column(152)["stone-path"], ROWS, "+2")
  equal(next(column(151)), "grass-1", "+1 not set: grass")
  flow.set_preset(flow.sides("concrete", "stone-path"))
end)

step("without cheat mode: tile ghosts instead, by the player's force", function(player)
  player.cheat_mode = false
  local rails = line(1, -100)
  dev("select", P, with(rails, flow.signal_beside(surface, rails[4], "rail-signal", 1)))
end, "idle")

step("  (ghosts where the tiles would go)", function(player)
  local w, e = flow.ghost_counts(surface, west(1, -100)), flow.ghost_counts(surface, east(1, -100))
  equal(w["concrete"], 220, "west: concrete ghosts")
  equal(e["stone-path"], 220, "east: stone path ghosts")
  equal(flow.tile_counts(surface, west(1, -100))["concrete"], nil, "no tiles set")
  local ghost = surface.find_entities_filtered { area = west(1, -100), type = "tile-ghost", limit = 1 }[1]
  equal(ghost.force.name, player.force.name, "the player's force")
end)

step("instant build off (settings window): ghosts even in cheat mode", function(player)
  player.cheat_mode = true
  in_settings(function() dev("set_checked", P, "settings_instant_build", false) end)
  dev("select", P, line(31, -100))
end, "idle")

step("  (ghosts)", function(player)
  equal(flow.ghost_counts(surface, west(31, -100))["stone-path"], 220, "ghosts")
  equal(flow.tile_counts(surface, west(31, -100))["stone-path"], nil, "no tiles")
  in_settings(function() dev("set_checked", P, "settings_instant_build", true) end)
end)

step("an empty preset queues nothing", function()
  flow.set_preset({})
  dev("select", P, line(61, -100))
  equal(dev("queue_length"), 0, "nothing queued")
end)

step("a preset of only removed tiles queues nothing (no error)", function()
  flow.set_preset({ [1] = "no-such-tile", [-1] = "no-such-tile-either" })
  dev("select", P, line(91, -100))
  equal(dev("queue_length"), 0, "nothing queued")
end)

step("removed tiles in a preset are skipped, the rest laid", function()
  flow.set_preset({ [1] = "no-such-tile", [2] = "concrete" })
  dev("select", P, line(121, -100))
end, "idle")

step("  (+2 laid)", function()
  equal(flow.tile_counts(surface, { { 111, -100 }, { 131, -100 + ROWS } })["concrete"], 2 * ROWS, "+2 both sides")
  flow.set_preset(flow.sides("concrete", "stone-path"))
end)

-- (green-refined-concrete: a base game tile no item places, so it can't be a
-- ghost, and set it couldn't be mined)
step("a tile nothing places is skipped: as ghosts (no error)", function()
  flow.set_preset(flow.sides("green-refined-concrete", "stone-path"))
  in_settings(function() dev("set_checked", P, "settings_instant_build", false) end)
  local rails = line(61, -40)
  dev("select", P, with(rails, flow.signal_beside(surface, rails[4], "rail-signal", 1)))
end, "idle")

step("  (and set at once)", function()
  in_settings(function() dev("set_checked", P, "settings_instant_build", true) end)
  equal(flow.ghost_counts(surface, west(61, -40))["green-refined-concrete"], nil, "no ghosts of it")
  equal(flow.ghost_counts(surface, east(61, -40))["stone-path"], 220, "the rest as ghosts")
  local rails = line(151, -40)
  dev("select", P, with(rails, flow.signal_beside(surface, rails[4], "rail-signal", 1)))
end, "idle")

step("  (not set)", function()
  equal(flow.tile_counts(surface, west(151, -40))["green-refined-concrete"], nil, "not set")
  equal(flow.tile_counts(surface, east(151, -40))["stone-path"], 220, "the rest set")
  flow.set_preset(flow.sides("concrete", "stone-path"))
end)

step("signals alone queue nothing, and a selection with them in the same tick is still built", function()
  local rails = line(151, -100)
  local signal = flow.signal_beside(surface, rails[4], "rail-signal", 1)
  -- (up to 1.2.5, a signals-only calculation left a hole at the queue's head and
  -- every calculation after it waited forever)
  dev("select", P, { signal })
  equal(dev("queue_length"), 0, "signals alone: nothing queued")
  dev("select", P, { signal })
  dev("select", P, with(rails, signal))
  equal(dev("queue_length"), 1, "the rails queued")
end, "idle")

step("  (built)", function()
  equal(flow.tile_counts(surface, west(151, -100))["concrete"], 220, "west")
end)

step("selections are built one after another", function()
  dev("select", P, line(1, -70))
  dev("select", P, line(31, -70))
  equal(dev("queue_length"), 2, "two queued")
end, "idle")

step("  (both built)", function()
  equal(flow.tile_counts(surface, east(1, -70))["stone-path"], 220, "first")
  equal(flow.tile_counts(surface, east(31, -70))["stone-path"], 220, "second")
end)

-- Work per tick: rails and tiles in the same tick, while there's budget. The
-- default (4000) does a line of 11 rails (40 each) and its 440 tiles (4 each)
-- in one tick.
step("work per tick: a small selection done in one tick, rails and tiles", function()
  dev("select", P, line(31, -40))
end, 1)

step("  (done)", function()
  equal(dev("queue_length"), 0, "done")
  equal(flow.tile_counts(surface, east(31, -40))["stone-path"], 220, "tiles")
end)

-- Work per tick 100: about 3 rails a tick, so 11 rails take 4 ticks before any tile.
local paced
step("work per tick paces the rails", function()
  set_global("railbow-work-per-tick", 100)
  paced = line(61, -70)
  dev("select", P, paced)
end, 2)

step("  (no tiles yet after 2 ticks)", function()
  equal(dev("queue_length"), 1, "still working")
  equal(flow.tile_counts(surface, east(61, -70))["stone-path"], nil, "no tiles yet")
end)

step("a rail removed during the calculation is skipped (no error)", function()
  for i = 8, 11 do paced[i].destroy() end
end, "idle")

step("  (tiles around the rails left)", function()
  local n = flow.tile_counts(surface, east(61, -70))["stone-path"] or 0
  check(n > 0 and n < 220, "some tiles, not all: " .. n)
end)

-- Work per tick 400: at most 100 tiles a tick, so 440 take 5 ticks (after the rails).
local counts = {}
step("work per tick paces the tiles", function()
  set_global("railbow-work-per-tick", 400)
  dev("select", P, line(91, -70))
end)
for k = 1, 8 do
  step("  (tick " .. k .. ")", function()
    local area = { { 81, -70 }, { 101, -70 + ROWS } }
    counts[k] = flow.tile_counts(surface, area)["stone-path"] or 0
    local before = counts[k - 1] or 0
    check(counts[k] - before <= 100, "at most 100 tiles a tick: " .. before .. " -> " .. counts[k])
  end)
end
step("  (all 440 in the end)", function()
  equal(counts[8], 440, "all tiles")
end)

-- Undo: a calculation spread over ticks is one undo item, even with another of
-- the player's actions landing in between. (At x = 185: no other step lays tiles there.)
local undo_before
local function our_item(player)
  local stack = player.undo_redo_stack
  for i = 1, stack.get_undo_item_count() do
    if stack.get_undo_tag(i, 1, "railbow_build") then return i end
  end
end
for k, mode in ipairs({ "instant", "ghosts" }) do
  local y0 = k == 1 and -100 or -60
  step("undo: one item for a calculation over many ticks (" .. mode .. ")", function(player)
    set_global("railbow-work-per-tick", 400)
    player.cheat_mode = mode == "instant"
    undo_before = player.undo_redo_stack.get_undo_item_count()
    dev("select", P, line(185, y0))
  end, 3)
  step("  (another action of the player's meanwhile)", function(player)
    equal(dev("queue_length"), 1, "still working")
    player.surface.create_entity { name = "wooden-chest", position = { 172.5, y0 + 0.5 }, force = "player", player = player, undo_index = 0 }
  end, "idle")
  step("  (two items: the calculation's, the chest's)", function(player)
    local stack = player.undo_redo_stack
    equal(stack.get_undo_item_count(), undo_before + 2, "two new items")
    local i = our_item(player)
    equal(i, 2, "the calculation's under the chest's")
    local laid = mode == "instant" and flow.tile_counts(surface, east(185, y0))["stone-path"]
      or flow.ghost_counts(surface, east(185, y0))["stone-path"]
    equal(laid, 220, "all laid")
    check(i and #stack.get_undo_item(i) >= 220, "the calculation's item holds them: " .. (i and #stack.get_undo_item(i) or 0))
    for j = 1, stack.get_undo_item_count() do
      if stack.get_undo_tag(j, 1, "railbow_build") then stack.remove_undo_item(j) break end
    end
  end)
end
step("  (back to normal)", function(player)
  player.cheat_mode = true
  set_global("railbow-work-per-tick", 4000)
end)

-- The null tile: the floor at its distances taken away; laid by hand first.
local NULL = "railbow-null-tile"
local function floor_by_hand(player, x, y0)
  local tiles = {}
  for tx = x - 10, x + 9 do for ty = y0, y0 + ROWS - 1 do tiles[#tiles + 1] = { name = "concrete", position = { tx, ty } } end end
  surface.set_tiles(tiles, true, true, true, false, player)
end
step("null tile: offered by the tile pickers (blueprintable)", function()
  check(prototypes.get_tile_filtered({ { filter = "blueprintable" } })[NULL], "blueprintable")
end)

step("null tile with instant build: the floor at its distances comes up", function(player)
  floor_by_hand(player, 185, -20)
  equal(flow.tile_counts(surface, east(185, -20))["concrete"], 220, "concrete laid by hand")
  equal(surface.get_tile(190, -15).hidden_tile, "grass-1", "on grass")
  local tiles = {}
  for d = 1, 10 do tiles[d] = NULL end
  tiles[-1] = "stone-path"
  flow.set_preset(tiles)
  dev("select", P, line(185, -20))
end, "idle")

step("  (grass again; nothing laid on the other side's null tiles either)", function()
  equal(flow.tile_counts(surface, east(185, -20))["grass-1"], 220, "east: grass")
  equal(flow.tile_counts(surface, east(185, -20))[NULL], nil, "no null tile laid")
  equal(flow.tile_counts(surface, west(185, -20))["grass-1"], 220, "west (both ways: the positive offsets): grass")
end)

step("null tile with ghosts: the floor marked for deconstruction", function(player)
  floor_by_hand(player, 185, 20)
  player.cheat_mode = false
  dev("select", P, line(185, 20))
end, "idle")

step("  (marked)", function(player)
  equal(#surface.find_tiles_filtered { area = east(185, 20), to_be_deconstructed = true }, 220, "east marked")
  equal(flow.tile_counts(surface, east(185, 20))["concrete"], 220, "still there, for the robots")
  equal(surface.count_entities_filtered { area = east(185, 20), type = "tile-ghost" }, 0, "no ghosts")
  player.cheat_mode = true
  flow.set_preset(flow.sides("concrete", "stone-path"))
end)

-- Cover: water east of a line at x = -25 (x -23 .. -16, clear of the rail).
-- A normal selection leaves it; shift + drag (a force selection) lays landfill
-- first, as ghosts or instantly; the "Cover tiles" setting is followed.
local function water_beside(y0)
  local tiles = {}
  for x = -23, -16 do for y = y0, y0 + ROWS - 1 do tiles[#tiles + 1] = { name = "water", position = { x, y } } end end
  surface.set_tiles(tiles)
end
local WATER_TILES = 8 * ROWS
local function water_area(y0) return { { -23, y0 }, { -15, y0 + ROWS } } end
step("cover: a normal selection with ghosts leaves water alone", function(player)
  player.cheat_mode = false
  water_beside(-100)
  dev("select", P, line(-25, -100))
end, "idle")

step("  (no ghosts on the water)", function()
  equal(surface.count_entities_filtered { area = water_area(-100), type = "tile-ghost" }, 0, "none")
  check((flow.ghost_counts(surface, east(-25, -100))["stone-path"] or 0) > 0, "on the ground beside it, yes")
end)

step("cover: shift + drag with ghosts: landfill ghosts first, the tiles on them", function()
  water_beside(-70)
  dev("select", P, line(-25, -70), nil, true)
end, "idle")

step("  (landfill and stone path ghosts on the water)", function()
  local ghosts = flow.ghost_counts(surface, water_area(-70))
  equal(ghosts["landfill"], WATER_TILES, "landfill")
  equal(ghosts["stone-path"], WATER_TILES, "stone path")
end)

step("cover: shift + drag, instant: the tiles on landfill", function(player)
  player.cheat_mode = true
  water_beside(-40)
  dev("select", P, line(-25, -40), nil, true)
end, "idle")

step("  (stone path, landfill under it)", function()
  equal(flow.tile_counts(surface, water_area(-40))["stone-path"], WATER_TILES, "stone path")
  equal(surface.get_tile(-20, -30).hidden_tile, "landfill", "on landfill")
end)

step("cover: the settings window's cover tiles come first (foundation, with Space Age)", function()
  if not prototypes.item["foundation"] then return end
  in_settings(function() dev("set_elem", P, "settings_cover_2", "foundation") end)
  equal(table.concat(flow.tool().cover_tiles, ","), "foundation", "empty slots close up")
  water_beside(-10)
  dev("select", P, line(-25, -10), nil, true)
end, "idle")

step("  (on foundation)", function()
  if not prototypes.item["foundation"] then return end
  equal(surface.get_tile(-20, 0).name, "stone-path", "stone path")
  equal(surface.get_tile(-20, 0).hidden_tile, "foundation", "on foundation")
  in_settings(function() dev("set_elem", P, "settings_cover_1", nil) end)  -- (reopened: closed up to the first)
  equal(#flow.tool().cover_tiles, 0, "none")
end)

step("a removed player's calculations go with them", function()
  set_global("railbow-work-per-tick", 100)
  dev("select", P, line(121, -70))
  dev("select", P, line(151, -70))
  equal(dev("queue_length"), 2, "two queued")
  -- (up to 1.2.5, removing entries while iterating skipped every other one)
  dev("player_removed", P)
  equal(dev("queue_length"), 0, "both gone")
  equal(dev("tool", P), nil, "their presets gone")
  dev("player_created", P)
  check(dev("tool", P), "a new player's presets again")
  set_global("railbow-work-per-tick", 4000)
end)

-- The configuration window, for the selected preset (then closed, with the clear filters window).
local function in_window(fn)
  if not flow.el("railbow_window") then dev("click", P, "railbow_button") end
  fn()
  dev("click", P, "railbow_window_close")
end
local function in_filters(fn)
  in_window(function()
    if not flow.el("railbow_clear_window") then dev("click", P, "clear_filters_button") end
    fn()
  end)
end
local function clear_of() return flow.tool().presets[flow.tool().selected_preset].clear end

local natural = {}
step("clear on, the default filters (an empty blacklist): trees, rocks and cliffs marked", function(player)
  player.cheat_mode = false
  flow.set_preset(flow.sides("concrete", "stone-path"))
  equal(clear_of(), nil, "a new preset: off")
  in_window(function() dev("set_checked", P, "clear_on", true) end)
  natural.tree = surface.create_entity { name = "tree-01", position = { 85.5, -30.5 } }
  natural.rock = surface.create_entity { name = "big-rock", position = { 96.5, -30.5 } }
  natural.cliff = surface.create_entity { name = "cliff", position = { 86, -22 }, cliff_orientation = "west-to-east" }
  natural.away = surface.create_entity { name = "tree-01", position = { 75.5, -30.5 } }
  for k, e in pairs(natural) do check(e, k .. " created") end
  -- (the game only marks cliffs for a force with cliff explosives)
  player.force.technologies["cliff-explosives"].researched = true
  natural.rails = line(91, -40)
  dev("select", P, natural.rails)
end, "idle")

step("  (marked, not the tree off the tiles)", function(player)
  check(natural.tree.to_be_deconstructed(), "the tree")
  check(natural.rock.to_be_deconstructed(), "the rock")
  check(natural.cliff.to_be_deconstructed(), "the cliff")
  check(not natural.away.to_be_deconstructed(), "the tree off the tiles")
  local rails = natural.rails
  natural.rails = nil
  for _, e in pairs(natural) do e.destroy() end
  -- a blacklisted tree, rocks not ticked
  in_filters(function()
    dev("set_checked", P, "clear_rocks", false)
    check(not flow.el("clear_entity_big-rock").enabled, "rocks greyed out")
    dev("click", P, "clear_entity_tree-02")
    equal(flow.el("clear_entity_tree-02").toggled, true, "pressed")
    dev("click", P, "clear_entity_tree-03")
    dev("click", P, "clear_entity_tree-03")
    equal(flow.el("clear_entity_tree-03").toggled, false, "and released")
  end)
  equal(table.concat(clear_of().entities, ","), "tree-02", "the pressed one listed")
  natural = {
    tree = surface.create_entity { name = "tree-01", position = { 85.5, -30.5 } },
    spared = surface.create_entity { name = "tree-02", position = { 85.5, -25.5 } },
    rock = surface.create_entity { name = "big-rock", position = { 96.5, -30.5 } },
  }
  dev("select", P, rails)
end, "idle")

step("  (the tree marked; the blacklisted one and the rock not)", function(player)
  check(natural.tree.to_be_deconstructed(), "the tree")
  check(not natural.spared.to_be_deconstructed(), "the blacklisted tree")
  check(not natural.rock.to_be_deconstructed(), "the rock (rocks not ticked)")
  for _, e in pairs(natural) do e.destroy() end
  -- instant, a whitelist: only the listed ones
  player.cheat_mode = true
  in_filters(function()
    dev("set_checked", P, "clear_rocks", true)
    dev("select_item", P, "clear_list", 2)
    dev("click", P, "clear_entity_tree-02")
    dev("click", P, "clear_entity_huge-rock")
  end)
  equal(clear_of().list, "whitelist", "a whitelist")
  natural = {
    tree = surface.create_entity { name = "tree-01", position = { 115.5, -30.5 } },
    rock = surface.create_entity { name = "big-rock", position = { 126.5, -30.5 } },
    listed = surface.create_entity { name = "huge-rock", position = { 126.5, -25.5 } },
  }
  dev("select", P, line(121, -40))
end, "idle")

step("  (instant build, a whitelist: the listed rock gone, the others there)", function()
  check(not natural.listed.valid, "the whitelisted rock removed")
  check(natural.tree.valid, "the tree left")
  check(natural.rock.valid, "the other rock left")
  natural.tree.destroy()
  natural.rock.destroy()
  in_window(function() dev("set_checked", P, "clear_on", false) end)
  equal(clear_of().on, false, "off again")
end)

-- Clearing decoratives: decals stay when tiles are laid over them, so they show it.
local function decorative_at(x, y, name)
  return #surface.find_decoratives_filtered { position = { x, y }, name = name } > 0
end
local function put(name, x, y)
  surface.create_decoratives { check_collision = false, decoratives = { { name = name, position = { x, y }, amount = 1 } } }
end
local function decoratives_of() return flow.tool().presets[flow.tool().selected_preset].decoratives end

step("decoratives not cleared: a decal stays on the tiles laid", function(player)
  player.cheat_mode = true
  flow.set_preset(flow.sides("concrete", "stone-path"))
  equal(decoratives_of(), nil, "a new preset: off")
  put("sand-decal", 25, 35)
  dev("select", P, line(31, 30))
end, "idle")

step("  (still there)", function()
  check((flow.tile_counts(surface, west(31, 30))["stone-path"] or 0) > 0, "tiles laid")
  check(decorative_at(25, 35, "sand-decal"), "the decal on them")
end)

step("clear decoratives on: those on the tiles laid gone, at once", function()
  in_window(function() dev("set_checked", P, "decoratives_on", true) end)
  equal(decoratives_of().on, true, "on")
  put("sand-decal", 65, 35)
  put("sand-decal", 55, 35)
  -- (19 tiles from the rail: no tile there)
  put("sand-decal", 80, 35)
  dev("select", P, line(61, 30))
end, "idle")

step("  (gone on the tiles, kept off them)", function()
  check(not decorative_at(65, 35, "sand-decal"), "east")
  check(not decorative_at(55, 35, "sand-decal"), "west")
  check(decorative_at(80, 35, "sand-decal"), "off the tiles")
end)

step("a whitelist, as ghosts: only the listed decoratives, at once", function()
  check(prototypes.decorative["sand-dune-decal"], "another decal")
  in_window(function()
    dev("click", P, "clear_filters_button")
    dev("click", P, "decorative_filters_button")
    check(flow.el("railbow_decoratives_window"), "the decorative filters open")
    equal(flow.el("railbow_clear_window"), nil, "the clear filters closed")
    dev("select_item", P, "decoratives_list", 2)
    dev("click", P, "decorative_nauvis_sand-decal")
    equal(flow.el("decorative_nauvis_sand-decal").toggled, true, "pressed")
  end)
  equal(flow.el("railbow_decoratives_window"), nil, "closed with the configuration window")
  equal(decoratives_of().list, "whitelist", "a whitelist")
  equal(table.concat(decoratives_of().decoratives, ","), "sand-decal", "the pressed one listed")
  in_settings(function() dev("set_checked", P, "settings_instant_build", false) end)
  put("sand-decal", 95, 35)
  put("sand-dune-decal", 96, 36)
  dev("select", P, line(91, 30))
end, "idle")

step("  (the listed decal gone under the ghosts, the other kept)", function()
  check((flow.ghost_counts(surface, east(91, 30))["stone-path"] or 0) > 0, "ghosts")
  check(not decorative_at(95, 35, "sand-decal"), "the listed one")
  check(decorative_at(96, 36, "sand-dune-decal"), "the other")
  in_settings(function() dev("set_checked", P, "settings_instant_build", true) end)
  in_window(function() dev("set_checked", P, "decoratives_on", false) end)
end)

step("the map editor builds instantly", function(player)
  player.cheat_mode = false
  flow.set_preset(flow.sides("concrete", "stone-path"))
  player.set_controller { type = defines.controllers.editor }
  game.tick_paused = false -- (the editor pauses the game)
  dev("select", P, line(1, -40))
end, "idle")

step("  (tiles set)", function(player)
  equal(flow.tile_counts(surface, east(1, -40))["stone-path"], 220, "tiles")
  player.set_controller { type = defines.controllers.god }
end)

flow.run("build")
