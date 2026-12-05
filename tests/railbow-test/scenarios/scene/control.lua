-- The portal scene recorder (lib/scene.lua, the test mod's control.lua): a
-- piece of the world frozen, a RailBow selection, a lamp built after; captured,
-- wiped, rebuilt and replayed, it comes out the same.
local flow = require("__railbow-test__/lib/flow")
local scene = require("__railbow-test__/lib/scene")
local step, check, equal, dev = flow.step, flow.check, flow.equal, flow.dev
local P = flow.P

local AREA = { left_top = { x = 280, y = -30 }, right_bottom = { x = 330, y = 30 } }
local HIDDEN = { x = 282, y = -25 }
local surface, rails, frozen, expected, part, selection

--- Entities in the area by name (characters left out).
local function entity_counts()
  local out = {}
  for _, e in pairs(surface.find_entities_filtered { area = AREA }) do
    if e.type ~= "character" then out[e.name] = (out[e.name] or 0) + 1 end
  end
  return out
end
local function decorative_count()
  return #surface.find_decoratives_filtered { area = AREA }
end
local function same(a, b, what)
  for k, v in pairs(a) do equal(b[k], v, what .. " " .. k) end
  for k, v in pairs(b) do equal(a[k], v, what .. " " .. k) end
end
local function snapshot()
  return { tiles = flow.tile_counts(surface, AREA), entities = entity_counts(), decoratives = decorative_count() }
end

step("a world: rails, a signal, trees, a rock, a decorative", function(player)
  surface = player.surface
  player.cheat_mode = true
  surface.request_to_generate_chunks({ 305, 0 }, 2)
  surface.force_generate_chunk_requests()
  flow.prepare_ground(surface, 280, -30, 330, 30)
  surface.destroy_decoratives { area = AREA }
  rails = flow.straight_line(surface, 301, -11, 11)
  check(flow.signal_beside(surface, rails[3], "rail-signal", 1, { 8 }), "a signal")
  check(surface.create_entity { name = "tree-01", position = { 292, -4 } }, "a tree")
  check(surface.create_entity { name = "tree-02", position = { 290, 6 } }, "another tree")
  check(surface.create_entity { name = "huge-rock", position = { 315, 4 } }, "a rock")
  -- (where the lamp will be: cut down after the freeze)
  check(surface.create_entity { name = "tree-01", position = { 304.5, 0.5 } }, "a tree in the lamp's way")
  surface.create_decoratives { check_collision = false, decoratives = { { name = "green-bush-mini", position = { 288, 0 }, amount = 1 } } }
  equal(decorative_count(), 1, "the decorative")
  -- (what a null tile would uncover: not what the ground would make up again)
  surface.set_tiles({ { name = "concrete", position = HIDDEN } }, true)
  surface.set_hidden_tile(HIDDEN, "sand-1")
end)

step("frozen, then a RailBow selection and a lamp built after", function()
  frozen = scene.freeze(surface, AREA)
  check(frozen.valid and frozen.name == "railbow-frozen", "the frozen surface")
  flow.set_preset(flow.sides("concrete", "refined-concrete"), "scene")
  selection = { entities = {}, alt = false, preset = dev("encode_preset", flow.tool().presets[1]) }
  for _, r in ipairs(rails) do
    selection.entities[#selection.entities + 1] = { name = r.name, position = r.position, direction = r.direction }
  end
  dev("select", P, rails)
end, "idle")

step("captured", function()
  for _, tree in pairs(surface.find_entities_filtered { position = { 304.5, 0.5 }, type = "tree" }) do tree.destroy() end
  check(surface.create_entity { name = "small-lamp", position = { 304.5, 0.5 }, force = "player" }, "a lamp")
  expected = snapshot()
  check((expected.tiles["refined-concrete"] or 0) > 0, "RailBow laid tiles")
  part = scene.capture(frozen, surface, AREA, game.forces["player"])
  equal(#scene.tile_list(part.tiles), 50 * 60, "every tile captured")
  check(#part.natural.entities == 4 and #part.natural.decoratives.list == 4, "trees, the rock, the decorative")
  check(part.blueprint ~= "", "a blueprint")
end)

step("wiped, rebuilt and replayed", function()
  flow.prepare_ground(surface, 280, -30, 330, 30)
  surface.destroy_decoratives { area = AREA }
  flow.set_preset({}, "empty")
  equal(scene.build(surface, part, AREA, game.forces["player"]), 0, "entities not built")
  equal(scene.replay(surface, P, selection), 0, "entities not found")
end, "idle")

step("the same as before", function()
  local now = snapshot()
  same(now.tiles, expected.tiles, "tiles")
  same(now.entities, expected.entities, "entities")
  equal(now.decoratives, expected.decoratives, "decoratives")
  equal(surface.get_tile(HIDDEN.x, HIDDEN.y).hidden_tile, "sand-1", "the tile under the concrete")
end)

step("restored: as frozen", function()
  scene.restore(frozen, surface, AREA)
  local now = snapshot()
  equal(now.entities["small-lamp"], nil, "no lamp")
  equal(now.tiles["refined-concrete"], nil, "no RailBow tiles")
  equal(now.entities["straight-rail"], #rails, "the rails")
  equal(surface.get_tile(HIDDEN.x, HIDDEN.y).hidden_tile, "sand-1", "the tile under the concrete")
end)

step("serialised", function()
  local back = load(scene.serialise(part))()
  equal(#scene.tile_list(back.tiles), 50 * 60, "tiles")
  equal(back.blueprint, part.blueprint, "blueprint")
end)

---@diagnostic disable-next-line: param-type-mismatch
local function recorder(fn, ...) return remote.call("railbow-scenes", fn, ...) end

step("recorder: no shot, no selection before a freeze", function(player)
  player.teleport({ 305, 0 })
  check(recorder("record_shot", P, "x").error, "refused")
  check(recorder("record_selection", P, {}, false), "a selection: a message")
end)

step("recorder: frozen, a selection recorded", function()
  equal(recorder("freeze", P), nil, "freeze error")
  -- (the rails put back by the restore)
  rails = surface.find_entities_filtered { area = AREA, name = "straight-rail" }
  local tool = flow.tool()
  tool.cover_tiles = { "landfill" }
  dev("set_tool", P, tool)
  dev("select", P, rails)
  equal(recorder("record_selection", P, rails, false), nil, "recorded")
end, "idle")

step("recorder: a bad name refused, the shot recorded", function()
  check(recorder("record_shot", P, "../bad").error, "a bad name refused")
  local result = recorder("record_shot", P, "test-scene")
  equal(result.error, nil, "error")
  equal(#result.warnings, 0, "warnings")
  local s = recorder("last_scene")
  equal(s.name, "test-scene", "name")
  equal(#s.selections, 1, "selections")
  equal(#s.selections[1].entities, #rails, "selected entities")
  equal(s.selections[1].cover_tiles[1], "landfill", "the selection's cover tiles")
  equal(s.cover_tiles[1], "landfill", "the scene's cover tiles")
  check(dev("parse_preset", s.selections[1].preset), "the selection's preset parses")
  check(s.mods["RailBow"], "mods")
  equal(#s.windows, 0, "windows")
  check(#s.tiles.rows > 0 and s.blueprint ~= "", "the world")
  check(type(s.daytime) == "number" and s.scale and s.resolution.width, "daytime, scale, resolution")
  equal(s.planet, "nauvis", "planet")
end)

step("recorder: a selected rail gone, a warning", function()
  rails[1].destroy()
  equal(#recorder("record_shot", P, "test-scene").warnings, 1, "warnings")
end)

flow.run("scene")
