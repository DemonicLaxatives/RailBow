-- Connected track through every rail type, one way (a signal at the start):
-- the left of the direction of travel keeps the negative offsets all along,
-- through curves, diagonals, ramps and elevated rails. Needs elevated-rails.
--
-- Four tiles: A for -10..-2, B for -1, C for +1, D for +2..+10. B and C meet at
-- the rail; if the sides swapped anywhere, A would meet C or D (or D meet A or B).
local flow = require("__railbow-test__/lib/flow")
local step, check, equal, dev = flow.step, flow.check, flow.equal, flow.dev
local P = flow.P
local A, B, C, D = "concrete", "refined-concrete", "stone-path", "hazard-concrete-left"

local surface
local tracks = {}

local function preset()
  local tiles = { [-1] = B, [1] = C }
  for d = 2, 10 do tiles[-d], tiles[d] = A, D end
  return tiles
end

--- A track: straight rails north, then the rails of `sequence` in turn,
--- connected, one segment (no forks).
local function build(x, y, sequence)
  local rails = flow.straight_line(surface, x, y, y + 8)
  local taken = {}
  for _, r in ipairs(rails) do taken[r.unit_number] = true end
  local last, start = rails[1], rails[#rails]
  -- (the track stays one segment, no forks: it ends at the new rail)
  local function unbranched(r)
    for d = 0, 1 do
      if start.get_rail_segment_end(d) == r then return true end
    end
    return false
  end
  for _, name in ipairs(sequence) do
    local r = flow.extend(surface, last, name, taken, (name == "rail-ramp" or last.name == "rail-ramp") and 10 or 6, unbranched)
    check(r, name .. " connecting to " .. last.name .. " at " .. serpent.line(last.position))
    taken[r.unit_number] = true
    rails[#rails + 1] = r
    last = r
  end
  return rails
end

-- (every rail type, in an order where each connects to the one before)
local GROUND = { "curved-rail-a", "curved-rail-b", "straight-rail", "curved-rail-b", "half-diagonal-rail", "curved-rail-a" }
local ELEVATED = { "rail-ramp", "elevated-straight-rail", "elevated-curved-rail-a", "elevated-curved-rail-b",
  "elevated-straight-rail", "elevated-curved-rail-b", "elevated-half-diagonal-rail", "elevated-curved-rail-a" }

--- Tiles of the given names in an area, as a set of "x,y".
local function tile_set(area, names)
  local s = {}
  for _, t in pairs(surface.find_tiles_filtered { area = area, name = names }) do
    s[t.position.x .. "," .. t.position.y] = true
  end
  return s
end

--- Every tile of `from` with no 4-neighbour in `forbidden`; the offenders.
local function touching(from, forbidden)
  local bad = {}
  for k in pairs(from) do
    local x, y = k:match("^(-?%d+),(-?%d+)$")
    x, y = tonumber(x), tonumber(y)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      if forbidden[(x + d[1]) .. "," .. (y + d[2])] then bad[#bad + 1] = k end
    end
  end
  return bad
end

local function count(s) local n = 0 for _ in pairs(s) do n = n + 1 end return n end

step("setup", function(player)
  check(script.active_mods["elevated-rails"], "needs elevated-rails (tests/run.sh tracks elevated-rails)")
  surface = player.surface
  flow.prepare_ground(surface, -60, -120, 280, 60)
  player.teleport({ -55, -115 })
  player.cheat_mode = true
  flow.set_preset(preset())
end)

step("a ground track: straight, curves, diagonal, and back", function()
  tracks.ground = build(1, 1, GROUND)
end)

step("an elevated track: straight, ramp, elevated straight, curves, diagonal", function()
  tracks.elevated = build(201, 1, ELEVATED)
end)

for _, name in ipairs({ "ground", "elevated" }) do
  local area = name == "ground" and { { -50, -110 }, { 70, 30 } } or { { 140, -110 }, { 270, 30 } }
  step(name .. ", one way: built", function()
    local rails = tracks[name]
    local signal = flow.signal_beside(surface, rails[3], "rail-signal", 1)
    check(signal, "signal")
    local selection = { signal }
    for _, r in ipairs(rails) do selection[#selection + 1] = r end
    dev("select", P, selection)
  end, "idle")

  step(name .. ", one way: the sides never swap", function()
    local a, b, c, d = tile_set(area, { A }), tile_set(area, { B }), tile_set(area, { C }), tile_set(area, { D })
    check(count(a) > 200 and count(d) > 200, "both sides laid: " .. count(a) .. " A, " .. count(d) .. " D")
    local bad = touching(a, c)
    for _, k in ipairs(touching(a, d)) do bad[#bad + 1] = k end
    for _, k in ipairs(touching(d, b)) do bad[#bad + 1] = k end
    if #bad > 0 then
      -- (the map, for the log: A B C D as above)
      for y = area[1][2], area[2][2] - 1 do
        local row = ""
        for x = area[1][1], area[2][1] - 1 do
          local k = x .. "," .. y
          row = row .. (a[k] and "A" or b[k] and "B" or c[k] and "C" or d[k] and "D" or ".")
        end
        if row:find("[ABCD]") then log(string.format("NOTE %4d ", y) .. row) end
      end
    end
    equal(#bad, 0, "tiles touching the other side (first: " .. tostring(bad[1]) .. ")")
  end)

  step(name .. ", both ways (no signal): positive offsets only", function()
    flow.prepare_ground(surface, area[1][1], area[1][2], area[2][1], area[2][2])
    if name == "ground" then tracks.ground = build(1, 1, GROUND) else tracks.elevated = build(201, 1, ELEVATED) end
    dev("select", P, tracks[name])
  end, "idle")

  step(name .. ", both ways: no negative offsets", function()
    equal(count(tile_set(area, { A, B })), 0, "no A or B")
    check(count(tile_set(area, { D })) > 400, "D on both sides")
  end)
end

flow.run("tracks")
