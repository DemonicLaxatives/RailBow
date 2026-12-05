-- Portal scenes: a piece of the world kept before RailBow touches it (a copy on
-- a hidden surface), captured into a table (tiles, trees/rocks/cliffs and
-- decoratives, the built entities as a blueprint), rebuilt from it, and RailBow
-- selections replayed on it. Used by the recorder (control.lua) and the portal
-- scenario.
local scene = {}

local FROZEN = "railbow-frozen"
local NATURAL = { "tree", "simple-entity", "cliff" }
-- (a tile's name is a letter in its row, so a scene file stays small)
local LETTERS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

---@diagnostic disable-next-line: param-type-mismatch
local function dev(fn, ...) return remote.call("railbow-dev", fn, ...) end

--- What the screen shows: centred on `camera`, 32 pixels a tile at zoom 1.
--- @return BoundingBox
function scene.view_area(camera, zoom, resolution)
  local w, h = resolution.width / (32 * zoom) / 2, resolution.height / (32 * zoom) / 2
  local x, y = camera.x or camera[1], camera.y or camera[2]
  return { left_top = { x = x - w, y = y - h }, right_bottom = { x = x + w, y = y + h } }
end

--- `area` grown to take in `positions`, plus `margin` on every side, on whole tiles.
--- @return BoundingBox
function scene.grow(area, positions, margin)
  local x0, y0, x1, y1 = area.left_top.x, area.left_top.y, area.right_bottom.x, area.right_bottom.y
  for _, p in ipairs(positions) do
    x0, y0, x1, y1 = math.min(x0, p.x), math.min(y0, p.y), math.max(x1, p.x), math.max(y1, p.y)
  end
  return { left_top = { x = math.floor(x0 - margin), y = math.floor(y0 - margin) },
    right_bottom = { x = math.ceil(x1 + margin), y = math.ceil(y1 + margin) } }
end

function scene.inside(inner, outer)
  return inner.left_top.x >= outer.left_top.x and inner.left_top.y >= outer.left_top.y
    and inner.right_bottom.x <= outer.right_bottom.x and inner.right_bottom.y <= outer.right_bottom.y
end

--- `area` with `outer`'s limits.
function scene.clip(area, outer)
  return { left_top = { x = math.max(area.left_top.x, outer.left_top.x), y = math.max(area.left_top.y, outer.left_top.y) },
    right_bottom = { x = math.min(area.right_bottom.x, outer.right_bottom.x), y = math.min(area.right_bottom.y, outer.right_bottom.y) } }
end

local function copy_area(from, to, area)
  from.clone_area { source_area = area, destination_area = area, destination_surface = to,
    clone_tiles = true, clone_entities = true, clone_decoratives = true,
    clear_destination_entities = true, clear_destination_decoratives = true, expand_map = true,
    create_build_effect_smoke = false }
  -- (clone_area leaves out the tile under a floor: what a null tile uncovers)
  for _, t in pairs(from.find_tiles_filtered { area = area, has_hidden_tile = true }) do
    to.set_hidden_tile(t.position, t.hidden_tile)
  end
end

--- `area` of `surface` copied onto the hidden surface, at the same positions.
--- @return LuaSurface
function scene.freeze(surface, area)
  local frozen = game.get_surface(FROZEN)
  if not frozen then
    frozen = game.create_surface(FROZEN)
    frozen.generate_with_lab_tiles = true
    for _, force in pairs(game.forces) do force.set_surface_hidden(frozen, true) end
  end
  copy_area(surface, frozen, area)
  -- (clone_area copies characters too)
  for _, c in pairs(frozen.find_entities_filtered { area = area, type = "character" }) do c.destroy() end
  return frozen
end

local function clear(surface, area)
  for _, e in pairs(surface.find_entities_filtered { area = area }) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end
  surface.destroy_decoratives { area = area }
end

--- The frozen copy put back over `area` of `surface`.
function scene.restore(frozen, surface, area)
  clear(surface, area)
  copy_area(frozen, surface, area)
  for _, c in pairs(surface.find_entities_filtered { area = area, type = "character" }) do
    if not c.player then c.destroy() end
  end
end

--- `area`: its ground and nature from `frozen`, the force's entities from `surface`.
--- @return {tiles: table, natural: {entities: table[], decoratives: {names: string[], list: number[]}}, blueprint: string}
function scene.capture(frozen, surface, area, force)
  local x0, y0 = area.left_top.x, area.left_top.y
  local width, height = area.right_bottom.x - x0, area.right_bottom.y - y0
  local tiles = { left = x0, top = y0, width = width, height = height, names = {}, rows = {}, hidden = {} }
  local letter_of = {}
  for y = y0, y0 + height - 1 do
    local row = {}
    for x = x0, x0 + width - 1 do
      local tile = frozen.get_tile(x, y)
      local name = tile.name
      if not letter_of[name] then
        tiles.names[#tiles.names + 1] = name
        letter_of[name] = LETTERS:sub(#tiles.names, #tiles.names)
        if letter_of[name] == "" then error("more than " .. #LETTERS .. " kinds of tile") end
      end
      row[#row + 1] = letter_of[name]
      if tile.hidden_tile then tiles.hidden[#tiles.hidden + 1] = { x = x, y = y, name = tile.hidden_tile } end
    end
    tiles.rows[#tiles.rows + 1] = table.concat(row)
  end
  local entities = {}
  for _, e in pairs(frozen.find_entities_filtered { area = area, type = NATURAL }) do
    local n = { name = e.name, position = e.position }
    if e.type == "cliff" then n.cliff_orientation = e.cliff_orientation else n.variation = e.graphics_variation end
    entities[#entities + 1] = n
  end
  -- (decoratives are many: a name list, then name index, x, y, amount for each)
  local decoratives, index_of = { names = {}, list = {} }, {}
  for _, d in pairs(frozen.find_decoratives_filtered { area = area }) do
    local name = d.decorative.name
    if not index_of[name] then
      decoratives.names[#decoratives.names + 1] = name
      index_of[name] = #decoratives.names
    end
    local l = decoratives.list
    l[#l + 1], l[#l + 2], l[#l + 3], l[#l + 4] = index_of[name], d.position.x, d.position.y, d.amount
  end
  local blueprint = ""
  local inventory = game.create_inventory(1)
  local stack = inventory[1]
  stack.set_stack("blueprint")
  local mapping = stack.create_blueprint { surface = surface, force = force, area = area, always_include_tiles = false,
    include_entities = true, include_modules = true, include_station_names = true, include_trains = true, include_fuel = true }
  if next(mapping) then blueprint = stack.export_stack() end
  inventory.destroy()
  return { tiles = tiles, natural = { entities = entities, decoratives = decoratives }, blueprint = blueprint }
end

--- The tiles scene.capture keeps, one by one: {name, position}.
function scene.tile_list(tiles)
  local out = {}
  for r, row in ipairs(tiles.rows) do
    for c = 1, #row do
      local i = LETTERS:find(row:sub(c, c), 1, true)
      out[#out + 1] = { name = tiles.names[i], position = { x = tiles.left + c - 1, y = tiles.top + r - 1 } }
    end
  end
  return out
end

--- `area` of `surface` made what `part` (from scene.capture) holds, with
--- `part.tiles_after` (tiles placed after the freeze) if it has them, before
--- the entities (landfill under a rail); how many entities couldn't be built.
--- @return integer
function scene.build(surface, part, area, force)
  clear(surface, area)
  surface.set_tiles(scene.tile_list(part.tiles), true, true, true, false)
  for _, h in ipairs(part.tiles.hidden) do surface.set_hidden_tile({ h.x, h.y }, h.name) end
  if part.tiles_after and #part.tiles_after > 0 then surface.set_tiles(part.tiles_after, true, true, true, false) end
  for _, n in ipairs(part.natural.entities) do
    local e = surface.create_entity { name = n.name, position = n.position, cliff_orientation = n.cliff_orientation }
    if e and n.variation then e.graphics_variation = n.variation end
  end
  local decoratives, d = {}, part.natural.decoratives
  for i = 1, #d.list, 4 do
    decoratives[#decoratives + 1] = { name = d.names[d.list[i]], position = { d.list[i + 1], d.list[i + 2] }, amount = d.list[i + 3] }
  end
  if #decoratives > 0 then surface.create_decoratives { check_collision = false, decoratives = decoratives } end
  local failed = 0
  if part.blueprint ~= "" then
    local inventory = game.create_inventory(1)
    local stack = inventory[1]
    stack.import_stack(part.blueprint)
    -- (the blueprint keeps the map positions it was made at: absolute snapping
    -- in the cell at the origin puts everything back there)
    stack.blueprint_snap_to_grid = { x = 2, y = 2 }
    stack.blueprint_absolute_snapping = true
    stack.blueprint_position_relative_to_grid = { x = 0, y = 0 }
    local ghosts = stack.build_blueprint { surface = surface, force = force, position = { x = 0.5, y = 0.5 },
      build_mode = defines.build_mode.forced, raise_built = false }
    -- (again while it helps: an elevated rail needs what holds it up built first)
    local left = ghosts
    repeat
      local before, retry = #left, {}
      for _, g in pairs(left) do
        if g.valid and g.type == "entity-ghost" and not g.revive() then
          -- (a tree that was cut down after the freeze, back from the frozen copy)
          for _, n in pairs(surface.find_entities_filtered { area = g.bounding_box, type = NATURAL }) do n.destroy() end
          if not g.revive() then retry[#retry + 1] = g end
        end
      end
      left = retry
    until #left == 0 or #left == before
    failed = #left
    inventory.destroy()
  end
  return failed
end

--- A recorded selection replayed through RailBow with its preset; how many of
--- its entities weren't found (they're left out).
--- @return integer
function scene.replay(surface, player_index, selection)
  local preset = dev("parse_preset", selection.preset)
  if not preset then error("the selection's preset doesn't import") end
  local tool = dev("tool", player_index)
  tool.presets, tool.selected_preset = { preset }, 1
  tool.cover_tiles = selection.cover_tiles
  dev("set_tool", player_index, tool)
  local found, missing = {}, 0
  for _, e in ipairs(selection.entities) do
    local entity = surface.find_entity(e.name, e.position)
    if entity then found[#found + 1] = entity else missing = missing + 1 end
  end
  dev("select", player_index, found, nil, selection.alt)
  return missing
end

--- A table as a Lua file that returns it.
function scene.serialise(t)
  return "return " .. serpent.line(t, { comment = false })
end

return scene
