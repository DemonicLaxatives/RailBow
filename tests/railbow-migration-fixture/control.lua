-- Used by tests/migrate-save.sh. When the save is created (with a copy of RailBow
-- whose version is 0.0.1), it replaces RailBow's storage with what 1.2.5 left: a
-- queued calculation (with its script inventory, in the old format) and presets,
-- one of them broken. When the save is loaded with the real mod, the version
-- change makes the game raise on_configuration_changed: RailBow's runs first (this
-- mod depends on it), then this one checks the result; and the game runs a few
-- ticks, so the calculator would trip over anything left in the old format.
---@diagnostic disable-next-line: param-type-mismatch
local function dev(fn, ...) return remote.call("railbow-dev", fn, ...) end

script.on_init(function()
  local inventory = game.create_inventory(1)
  dev("set_storage", {
    railbow_tools = {
      [1] = {
        presets = {
          { name = "default", tiles = {}, mode = "vote" },
          { name = "Rainbow", tiles = { [-1] = "concrete", [2] = "stone-path" }, mode = "vote" },
        },
        selected_preset = 2, opened_preset = 2, copied_tile = "concrete",
      },
      -- (broken: no presets, selection out of range)
      [2] = { presets = {}, selected_preset = 3, opened_preset = 1 },
    },
    -- 1.2.5's calculation format
    railbow_calculation_queue = {
      {
        player_index = 1,
        inventory = inventory,
        mask_calculation = {
          tiles = { [1] = "concrete" }, tiles_min = 1, tiles_max = 1, rails = {}, drive_directions = {},
          p0 = { x = 0.5, y = 0.5 }, tile_map = {}, tile_array = {},
          iteration_state = { n_steps = 3, last_step = 1, calculation_complete = false },
        },
        tile_calculation = { instant_build = false, iteration_state = { n_steps = 0, last_step = 0, calculation_complete = false } },
      },
    },
  })
  storage.old_inventory = inventory
  log("MIGRATION FIXTURE written")
end)

script.on_configuration_changed(function()
  local s = dev("storage")
  local problems = {}
  local function check(cond, msg) if not cond then problems[#problems + 1] = msg end end
  check(s.railbow_calculation_queue and #s.railbow_calculation_queue == 0, "the old calculation dropped")
  check(not storage.old_inventory.valid, "its script inventory destroyed")
  local t1 = s.railbow_tools[1]
  check(t1 and #t1.presets == 2, "player 1: both presets kept")
  check(t1 and t1.presets[2].name == "Rainbow" and t1.presets[2].tiles[-1] == "concrete" and t1.presets[2].tiles[2] == "stone-path", "player 1: Rainbow as it was")
  check(t1 and t1.selected_preset == 2, "player 1: selection kept")
  check(t1 and t1.opened_preset == nil, "player 1: the open preset (gone since 1.3) dropped")
  check(t1 and t1.copied_tile == "concrete", "player 1: the copied tile kept")
  local t2 = s.railbow_tools[2]
  check(t2 and #t2.presets == 1 and t2.selected_preset == 1 and t2.opened_preset == nil, "player 2: repaired")
  if #problems == 0 then
    log("MIGRATION CHECKED")
  else
    log("MIGRATION FAIL: " .. table.concat(problems, "; "))
  end
end)

-- (a few ticks with the calculator running)
script.on_event(defines.events.on_tick, function(e)
  if e.tick == storage.check_tick then log("MIGRATION TICKS OK") end
  storage.check_tick = storage.check_tick or (e.tick + 5)
end)
