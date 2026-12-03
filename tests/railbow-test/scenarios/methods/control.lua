-- Not a test: the same tracks laid with each mode (pattern.MODES: where sides
-- meet), to compare them: per layout and mode a text map
-- (methods-<layout>-<mode>.txt: each tile's offset, 1-9 on the right, a-i on the
-- left (-1 is a), # for rails, . for none). tests/methods.sh runs it headless and
-- draws the maps side by side.
--
-- Layouts: parallel tracks (4 and 6 apart, the first curving away), a 90 degree
-- crossing, a straight crossed by a diagonal, and a branch leaving a straight;
-- each with trains both ways ("-both") and one way ("-oneway": a signal on each
-- track). The preset: a colour per distance, with gaps (4 and 7) and a lone
-- border at 8.
local flow = require("__railbow-test__/lib/flow")
local dev = flow.dev
local P = flow.P

local METHODS = { "nearest", "left", "right" }
local TILES = {
  [1] = "red-refined-concrete", [2] = "orange-refined-concrete", [3] = "yellow-refined-concrete",
  [5] = "green-refined-concrete", [6] = "cyan-refined-concrete", [8] = "blue-refined-concrete",
  [-1] = "pink-refined-concrete", [-2] = "purple-refined-concrete", [-3] = "black-refined-concrete",
  [-5] = "brown-refined-concrete", [-6] = "acid-refined-concrete", [-8] = "refined-hazard-concrete-left",
}
local CELL = 60 -- tiles between layouts (and between methods)
local RAIL_TYPES = { "straight-rail", "curved-rail-a", "curved-rail-b", "half-diagonal-rail" }

local surface
local maps = {}

local LETTERS = "abcdefghi"
local function text_map(area)
  local by_name = {}
  for d, name in pairs(TILES) do by_name[name] = d > 0 and tostring(d) or LETTERS:sub(-d, -d) end
  local rails = {}
  for _, r in pairs(surface.find_entities_filtered { area = area, type = RAIL_TYPES }) do
    rails[math.floor(r.position.x) .. "," .. math.floor(r.position.y)] = true
  end
  local lines = {}
  for y = area[1][2], area[2][2] - 1 do
    local row = {}
    for x = area[1][1], area[2][1] - 1 do
      local c = by_name[surface.get_tile(x, y).name] or "."
      if rails[x .. "," .. y] then c = "#" end
      row[#row + 1] = c
    end
    lines[#lines + 1] = table.concat(row)
  end
  return table.concat(lines, "\n") .. "\n"
end

local function add_all(into, list) for _, e in ipairs(list) do into[#into + 1] = e end end

--- Rails of `name` connected one after another from `first`, accepted by `accept`.
local function chain(first, names, accept)
  local rails, taken, last = { first }, { [first.unit_number] = true }, first
  for _, name in ipairs(names) do
    local r = flow.extend(surface, last, name, taken, 6, accept and function(r) return accept(r, last) end)
    if not r then break end
    taken[r.unit_number] = true
    rails[#rails + 1] = r
    last = r
  end
  return rails
end

local function ns_line(x, y0, y1) return flow.straight_line(surface, x, y0, y1) end
local function ew_line(y, x0, x1)
  local rails = {}
  for x = x0, x1, 2 do
    local r = surface.create_entity { name = "straight-rail", position = { x, y }, direction = defines.direction.east, force = "player" }
    if r then rails[#rails + 1] = r end
  end
  return rails
end

--- A signal on one rail of each line (the one-way layouts).
local function signals(lines)
  local out = {}
  for _, line in ipairs(lines) do
    -- (a straight rail: signal_beside doesn't do curves)
    local rail
    for i = #line, 1, -1 do
      if line[i].name == "straight-rail" and line[i].direction % 4 == 0 then rail = line[i] break end
    end
    if rail then
      local s = flow.signal_beside(surface, rail, "rail-signal", 1) or flow.signal_beside(surface, rail, "rail-signal", -1)
      if s then out[#out + 1] = s end
    end
  end
  return out
end

--- The layouts, each around (cx, cy): its lines of rails.
local LAYOUTS = {
  parallel = function(cx, cy)
    local a = ns_line(cx - 4, cy - 10, cy + 20)
    add_all(a, chain(a[1], { "curved-rail-a", "curved-rail-b", "straight-rail", "straight-rail" }))
    return { a, ns_line(cx, cy - 20, cy + 20), ns_line(cx + 6, cy - 20, cy + 20) }
  end,
  crossing = function(cx, cy)
    return { ns_line(cx, cy - 20, cy + 20), ew_line(cy, cx - 20, cx + 20) }
  end,
  diagonal = function(cx, cy)
    local ns = ns_line(cx, cy - 20, cy + 20)
    local first = surface.create_entity { name = "straight-rail", position = { cx - 15, cy + 15 }, direction = defines.direction.northeast, force = "player" }
    local names = {}
    for i = 1, 16 do names[i] = "straight-rail" end
    -- (north-east, across the line)
    local diag = first and chain(first, names, function(r, last)
      return r.direction == defines.direction.northeast and r.position.x > last.position.x
    end) or {}
    return { ns, diag }
  end,
  junction = function(cx, cy)
    local ns = ns_line(cx, cy - 20, cy + 20)
    -- (a branch leaving the middle of the line, curving east)
    local from = ns[math.floor(#ns / 2) + 3]
    -- (no piece west or south of the one before, none heading straight north: it turns east)
    local branch = chain(from, { "curved-rail-a", "curved-rail-b", "straight-rail", "straight-rail", "curved-rail-b", "curved-rail-a",
      "straight-rail", "straight-rail", "straight-rail" },
      function(r, last) return r.position.x >= last.position.x and r.position.y <= last.position.y and r.direction ~= defines.direction.north end)
    table.remove(branch, 1)
    return { ns, branch }
  end,
}
local ORDER = { "parallel", "crossing", "diagonal", "junction" }

local function lay(method, column)
  local tool = flow.tool()
  tool.presets = { { name = method, tiles = TILES, mode = method } }
  tool.selected_preset = 1
  dev("set_tool", P, tool)
  for row, name in ipairs(ORDER) do
    for k, oneway in ipairs({ false, true }) do
      local cx, cy = column * CELL * 2 + (k - 1) * CELL, (row - 1) * CELL
      local lines = LAYOUTS[name](cx, cy)
      local entities = {}
      for i, line in ipairs(lines) do
        if #line < 3 then log("LOOK " .. name .. ": line " .. i .. " has only " .. #line .. " rails") end
        add_all(entities, line)
      end
      if oneway then add_all(entities, signals(lines)) end
      dev("select", P, entities)
      local layout = name .. (oneway and "-oneway" or "-both")
      log("LOOK laid " .. layout .. " (" .. method .. ")")
      maps[#maps + 1] = { path = "methods-" .. layout .. "-" .. method .. ".txt", area = { { cx - 22, cy - 22 }, { cx + 22, cy + 22 } } }
    end
  end
end

local done_tick
local function tick(e)
  local player = game.get_player(P)
  if not player then return end
  if e.tick == 30 then
    surface = player.surface
    surface.always_day = true
    local w, h = #METHODS * CELL * 2, #ORDER * CELL
    surface.request_to_generate_chunks({ w / 2, h / 2 }, math.ceil(math.max(w, h) / 64) + 2)
    surface.force_generate_chunk_requests()
    flow.prepare_ground(surface, -CELL / 2, -CELL / 2, w, h)
    player.cheat_mode = true
    dev("set_setting", "railbow-tile-calculations-per-tick", 100000)
    dev("set_setting", "railbow-rail-calculations-per-tick", 1000)
    for i, method in ipairs(METHODS) do lay(method, i - 1) end
  elseif e.tick > 30 and not done_tick and dev("queue_length") == 0 then
    for _, map in ipairs(maps) do helpers.write_file(map.path, text_map(map.area)) end
    log("LOOK maps written")
    helpers.write_file("look-done", "")
    done_tick = e.tick
    -- (headless, as a test scenario: end the run)
    pcall(script.finish_test, true)
  end
end

-- (an error ends the run, logged, instead of leaving the game on an error dialog)
local failed = false
script.on_event(defines.events.on_tick, function(e)
  if failed then return end
  local ok, err = pcall(tick, e)
  if not ok then
    failed = true
    log("LOOK ERROR: " .. tostring(err))
    helpers.write_file("look-error", tostring(err))
    helpers.write_file("look-done", "")
  end
end)
