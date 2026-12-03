-- Shared pieces of the test scenarios: the step runner, RailBow's test hooks
-- (scripts/dev.lua), and building track.
--
--   local flow = require("__railbow-test__/lib/flow")
--   flow.step("name", function(player) ... end, wait)  -- wait: ticks, or "idle" (queue empty)
--   flow.run("scenario-name")
--
-- A failed check or error stops the scenario: "FAIL <step>: <message>" in the log.
local flow = {}

flow.P = 1 -- player index

---@diagnostic disable-next-line: param-type-mismatch
function flow.dev(fn, ...) return remote.call("railbow-dev", fn, ...) end
local dev = flow.dev

function flow.check(cond, msg) if not cond then error("CHECK FAILED: " .. msg, 2) end end
function flow.equal(a, b, msg) if a ~= b then error("CHECK FAILED: " .. msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local check = flow.check

function flow.tool() return dev("tool", flow.P) end
function flow.el(path) return dev("element", flow.P, path) end

--- Grass and nothing else over an area (no trees, rocks or water in the way).
function flow.prepare_ground(surface, x0, y0, x1, y1)
  local tiles = {}
  for x = x0, x1 - 1 do for y = y0, y1 - 1 do tiles[#tiles + 1] = { name = "grass-1", position = { x, y } } end end
  surface.set_tiles(tiles)
  for _, ent in pairs(surface.find_entities_filtered { area = { { x0, y0 }, { x1, y1 } } }) do
    if ent.type ~= "character" then ent.destroy() end
  end
  for _, ent in pairs(surface.find_entities_filtered { area = { { x0, y0 }, { x1, y1 } }, type = "tile-ghost" }) do ent.destroy() end
end

--- The tiles in an area by name: {name = count}.
function flow.tile_counts(surface, area)
  local out = {}
  for _, t in pairs(surface.find_tiles_filtered { area = area }) do out[t.name] = (out[t.name] or 0) + 1 end
  return out
end

--- Tile ghosts in an area by tile name.
function flow.ghost_counts(surface, area)
  local out = {}
  for _, g in pairs(surface.find_entities_filtered { area = area, type = "tile-ghost" }) do
    out[g.ghost_name] = (out[g.ghost_name] or 0) + 1
  end
  return out
end

--- A preset of the given tiles (by offset) for the player, selected.
function flow.set_preset(tiles, name)
  local tool = flow.tool()
  tool.presets = { { name = name or "test", tiles = tiles, mode = "vote" } }
  tool.selected_preset, tool.opened_preset = 1, nil
  dev("set_tool", flow.P, tool)
end

--- Two tiles: one for the left of the direction of travel (negative offsets),
--- one for the right (positive).
function flow.sides(left, right)
  local tiles = {}
  for d = 1, 10 do tiles[-d], tiles[d] = left, right end
  return tiles
end

function flow.connected(a, b)
  for i = 0, 1 do
    for j = 0, 2 do
      if a.get_connected_rail { rail_direction = i, rail_connection_direction = j } == b then return true end
    end
  end
  return false
end

--- A line of straight rails, north-south, at x, from y0 down to y1 (2 apart).
function flow.straight_line(surface, x, y0, y1)
  local rails = {}
  for y = y0, y1, 2 do
    rails[#rails + 1] = surface.create_entity { name = "straight-rail", position = { x, y }, direction = defines.direction.north, force = "player" }
    check(rails[#rails], "straight rail at " .. x .. "," .. y)
  end
  return rails
end

--- A rail of a type that connects to `rail`, within `reach` tiles, not one of
--- `taken` (the track so far), and accepted by `accept(new rail)` if given:
--- found by trying the positions and directions. `create_entity` without
--- placement checks for elevated rails (they'd need supports).
function flow.extend(surface, rail, name, taken, reach, accept)
  reach = reach or 10
  local p = rail.position
  local elevated = name:find("^elevated") ~= nil
  for dx = -reach, reach, 0.5 do
    for dy = -reach, reach, 0.5 do
      for dir = 0, 15 do
        local pos = { p.x + dx, p.y + dy }
        local ok = elevated or surface.can_place_entity { name = name, position = pos, direction = dir, force = "player" }
        if ok then
          local r = surface.create_entity { name = name, position = pos, direction = dir, force = "player" }
          if r then
            if flow.connected(r, rail) and not taken[r.unit_number] and (not accept or accept(r)) then return r end
            r.destroy()
          end
        end
      end
    end
  end
end

--- A rail signal beside `rail`, connected to it, facing `dir` (or any direction):
--- found by trying the positions next to it.
function flow.signal_beside(surface, rail, name, side_x, dirs)
  local p = rail.position
  for dy = -2, 2, 0.5 do
    for dx = -3, 3, 0.5 do
      if dx * side_x > 0 then
        for _, d in ipairs(dirs or { 0, 4, 8, 12 }) do
          local pos = { p.x + dx, p.y + dy }
          if surface.can_place_entity { name = name or "rail-signal", position = pos, direction = d, force = "player" } then
            local s = surface.create_entity { name = name or "rail-signal", position = pos, direction = d, force = "player" }
            if s and #s.get_connected_rails() > 0 then return s end
            if s then s.destroy() end
          end
        end
      end
    end
  end
end

local steps = {}
function flow.step(name, fn, wait) steps[#steps + 1] = { name = name, fn = fn, wait = wait or 1 } end

--- Runs the steps in order, from tick 5 on: a step's wait is ticks to wait after
--- it, or "idle" (until RailBow's calculation queue is empty, at most 600 ticks).
function flow.run(scenario)
  local i, next_tick, idle_since = 1, 5, nil
  script.on_event(defines.events.on_tick, function(e)
    if e.tick < next_tick then return end
    local current = steps[i - 1]
    if current and current.wait == "idle" then
      idle_since = idle_since or e.tick
      if dev("queue_length") > 0 then
        if e.tick - idle_since > 600 then
          log("FAIL " .. current.name .. ": the queue never emptied")
          script.finish_test(false)
        end
        return
      end
      idle_since = nil
    end
    local s = steps[i]
    if not s then
      log("TEST PASS " .. scenario .. ": " .. #steps .. " steps")
      script.finish_test(true)
      return
    end
    local player = game.get_player(flow.P)
    local ok, err = pcall(s.fn, player)
    if not ok then
      log("FAIL " .. s.name .. ": " .. tostring(err))
      script.finish_test(false)
      return
    end
    log("step ok: " .. s.name)
    i = i + 1
    next_tick = e.tick + (type(s.wait) == "number" and s.wait or 1)
  end)
end

return flow
