# Portal scene recorder Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Record portal screenshot scenes by playing (freeze the ground, use RailBow, frame the shot) and regenerate them with the current mod.

**Architecture:** A scene library in the test mod (`lib/scene.lua`) captures a cropped piece of the world (tiles, natural entities, a blueprint of built entities) and rebuilds it. The test mod's `control.lua` adds the commands and records selections; it writes each scene as a Lua file to `script-output`. The `portal` scenario rebuilds every scene, replays its selections through RailBow and takes the screenshot; `tests/look.sh portal` runs it once per (UI scale, mod set).

**Tech Stack:** Factorio 2.1 Lua API (`clone_area`, `create_blueprint`, `take_screenshot`, `serpent`), bash, python3 (json only).

**Spec:** `docs/superpowers/specs/2026-12-04-portal-scene-recorder-design.md`

## Global Constraints

- Nothing in the released mod changes except `scripts/dev.lua` hooks (only active with railbow-test).
- `CLAUDE.md`: no locale changes needed (the test mod's command help is plain text); unreleased changes in `changelog.txt` only if the released mod changes (it doesn't).
- Scene names: `^[%w_-]+$`.
- Margin around the selected entities and the picture: 16 tiles. Freeze area: the view plus one view's width/height on each side.
- Pictures: the recorded `display_resolution`, `display_scale` (via `custom-ui-scale`), `daytime` (frozen), no clouds, HUD hidden, character out of view.
- Scene files: `tests/railbow-test/scenes/<name>.lua` (returns the table) and `<name>.json` (`{scale, mods}`); `list.lua` returns the names, generated.
- Recording world: `~/Games/factorio` (`$FACTORIO`); scenes come from its `script-output/railbow-scenes/`.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; commit only when the developer asks.
- Before any `look.sh` run: `tests/run_all.sh` passes.

## Review Focus

- `/record-shot` with a picture reaching outside the frozen area: refused with a message naming the problem; nothing written.
- `/record-shot` or a selection before any `/freeze-world`: a message, nothing recorded.
- A selected rail removed after its selection: the shot is written with a warning; the replay skips the missing entity and still replays the rest.
- A scene whose mods aren't in `~/Games/factorio/mods` (or at another version): `look.sh portal` reports it and shoots the other scenes.
- A shot taken in map view (`render_mode == chart`): refused (the picture is only defined in the game view).

---

### Task 1: Exchange string hooks

**Files:**
- Modify: `scripts/dev.lua` (the `railbow-dev` interface)
- Test: `tests/railbow-test/scenarios/gui/control.lua` (one new step)

**Interfaces:**
- Produces: `dev("encode_preset", preset) -> string` (`string_window.encode`); `dev("parse_preset", text) -> RailBowPreset|nil` (`string_window.parse`, first return).

- [ ] **Step 1: Write the failing step** `"exchange hooks: a preset round-trips"`: encode `flow.tool().presets[1]`, parse it back, `flow.equal` on `name`, `mode`, and each tile offset; `parse_preset("nonsense")` is `nil`.
- [ ] **Step 2:** `tests/run.sh gui` → FAIL (`Unknown interface function encode_preset` or similar).
- [ ] **Step 3:** Add the two functions to the interface in `scripts/dev.lua`, requiring `scripts.gui.string_window`.
- [ ] **Step 4:** `tests/run.sh gui` → `TEST PASS gui: 48 steps`.
- [ ] **Step 5:** Commit when asked.

### Task 2: The scene library and its round-trip test

**Files:**
- Create: `tests/railbow-test/lib/scene.lua`
- Create: `tests/railbow-test/scenarios/scene/control.lua`
- Modify: `tests/run_all.sh` (add `scene` to the scenario loop)

**Interfaces:**
- Produces (in `scene`):
  - `scene.view_area(camera: MapPosition, zoom: number, resolution: {width, height}) -> BoundingBox` — 32 px a tile at zoom 1, centred on camera.
  - `scene.grow(area: BoundingBox, positions: MapPosition[], margin: number) -> BoundingBox` — union with the positions, plus margin.
  - `scene.inside(inner: BoundingBox, outer: BoundingBox) -> boolean`.
  - `scene.freeze(surface: LuaSurface, area: BoundingBox) -> LuaSurface` — the surface `railbow-frozen` (created if missing: no autoplace, hidden for all forces with `set_surface_hidden`), cleared, then `surface.clone_area` of `area` onto it at the same positions (tiles, entities, decoratives; `clear_destination_entities`, `expand_map`).
  - `scene.restore(frozen: LuaSurface, surface: LuaSurface, area: BoundingBox)` — the copy back (tile ghosts and entity ghosts in `area` destroyed first).
  - `scene.capture(frozen: LuaSurface, surface: LuaSurface, area: BoundingBox, force: LuaForce) -> {tiles, natural, blueprint}` — `tiles`: `{name, position, hidden?}` for every tile of `area` from `frozen`; `natural`: trees, simple-entities (rocks), cliffs (`cliff_orientation`) and decoratives (`find_decoratives_filtered`: name, position, amount) from `frozen`; `blueprint`: the export string of a blueprint made with `create_blueprint` over `area` of `surface`, force's entities, no tiles (empty string if none).
  - `scene.build(surface: LuaSurface, part: {tiles, natural, blueprint}, area: BoundingBox, force: LuaForce)` — clears `area` (non-character entities, decoratives), sets the tiles (hidden tiles too), creates natural entities and decoratives, builds the blueprint at its recorded position with every ghost revived.
  - `scene.replay(surface: LuaSurface, player_index: uint, selection: {entities: {name, position, direction}[], alt: boolean, preset: string}) -> integer` — parses `preset` (`dev("parse_preset")`), makes it the selected preset (`dev("set_tool")`), finds each entity (`surface.find_entity(name, position)`), calls `dev("select", player_index, found, nil, alt)`; returns how many weren't found.
  - `scene.serialise(t: table) -> string` — `"return " .. serpent.block(t, {comment = false})`.

- [ ] **Step 1: Write the failing scenario** `scene` (flow steps), on fresh ground away from spawn:
  1. Build a straight east–west line (`flow.straight_line`/`east_line` pattern) and a rail signal; put two trees and a rock beside it; a decorative.
  2. `scene.freeze` an area around it; set a two-sided preset (`flow.set_preset(flow.sides(...))`); `dev("select")` the rails; wait `"idle"`.
  3. Place a small lamp after the freeze. Record `flow.tile_counts` and entity counts by name in the area as `expected`.
  4. `part = scene.capture(...)`; wipe the area (`flow.prepare_ground`); `scene.build(surface, part, area, force)`; `scene.replay(...)` with the recorded selection; wait `"idle"`.
  5. Check: `flow.tile_counts` equals `expected` tile by tile name; entity counts by name equal (rails, signal, lamp, trees, rock); `scene.replay` returned 0.
  6. `scene.restore` puts the frozen copy back: no lamp, no RailBow tiles.
  7. `load(scene.serialise(part))()` gives a table with the same number of tiles.
- [ ] **Step 2:** `tests/run.sh scene` → FAIL (`module __railbow-test__/lib/scene not found`).
- [ ] **Step 3:** Implement `lib/scene.lua` to the interfaces above.
- [ ] **Step 4:** `tests/run.sh scene` → `TEST PASS scene: N steps`; `tests/run_all.sh` → `all passed`; lint (`tests/lint/check.sh`) → `0 problems`.
- [ ] **Step 5:** Commit when asked.

### Task 3: The recorder (commands, selections, scene files)

**Files:**
- Create: `tests/railbow-test/control.lua`
- Modify: `tests/railbow-test/scenarios/scene/control.lua` (steps through the remote interface)

**Interfaces:**
- Consumes: everything in Task 2's `scene`.
- Produces: commands `/freeze-world`, `/reset-world`, `/record-shot <name>`; remote interface `railbow-scenes`:
  - `freeze(player_index) -> string|nil` (error message or nil)
  - `reset(player_index) -> string|nil`
  - `record_selection(player_index, entities: LuaEntity[], alt: boolean)` (what the selection event handlers call; the test calls it beside `dev("select")`, since `dev` raises only RailBow's own handler)
  - `record_shot(player_index, name) -> string|nil, string[]` (error, warnings)
  - Files in `script-output/railbow-scenes/`: `<name>.lua` (`scene.serialise` of the scene table below), `<name>.json` (`{"scale": n, "mods": {name: version}}`), `<name>.png` (preview).
- Scene table: `{name, resolution = {width, height}, scale, daytime, camera = {position, zoom}, area, tiles, natural, blueprint, selections = {{entities, alt, preset}}, tiles_after = {{name, position}}, presets = {selected = i, list = {{string, hidden}}}, windows = {{name, location, mode?}}, mods}`.

Behaviour (storage per player: `frozen_area`, `selections`, `tiles_after`):
- `freeze`: area = `scene.grow` of `scene.view_area(player.position, player.zoom, player.display_resolution)` by one view each side; `scene.freeze`; clears `selections`, `tiles_after`. Message: the area's size.
- `reset`: no freeze → `"Nothing frozen: /freeze-world first"`; else `scene.restore` and clears `selections`, `tiles_after`.
- selection events (`on_player_selected_area`, `on_player_alt_selected_area`, item `railbow-selection-tool`, recording only): appends `{entities = {name, position, direction}...}, alt, preset = dev("encode_preset", selected preset)}`.
- `on_player_built_tile` / `on_robot_built_tile` while recording: appends to `tiles_after`.
- `record_shot`: errors (nothing written) for: no freeze; name not `^[%w_-]+$`; `player.render_mode == defines.render_mode.chart`; picture (`view_area`) not `inside` the frozen area. Area = `scene.grow(picture, every selected entity's position, 16)`, clipped to the frozen area. Warning per selected entity no longer on the surface. `daytime` = `surface.daytime`; presets: every preset encoded plus `hidden`, and `selected_preset`; windows: each of `railbow_window`, `railbow_preset_manager`, `railbow_string_window` (`tags.mode`), `railbow_settings_window`, `railbow_clear_window` present on `player.gui.screen`, with `location`; `mods = script.active_mods`. Preview: HUD hidden (`game_view_settings`), `game.take_screenshot{player, position, zoom, resolution, show_gui = true, path = "railbow-scenes/<name>.png"}` (in `pcall`; headless has none), HUD restored 60 ticks later.
- Commands print the error or warnings to the player.

- [ ] **Step 1: Write the failing steps** in the `scene` scenario: `remote.call("railbow-scenes", "record_shot", P, "x")` before freezing returns an error; `freeze`; a selection (`dev("select")` + `record_selection`); `record_shot(P, "../bad")` errors; `record_shot(P, "test-scene")` returns no error; `helpers` can't read files back, so check through `remote.call("railbow-scenes", "last_scene")` (add it: returns the last scene table): one selection, its `preset` parses, `mods.RailBow` set, `windows` empty, `#tiles > 0`; a selected rail destroyed, then `record_shot` warns once.
- [ ] **Step 2:** `tests/run.sh scene` → FAIL (`Unknown interface railbow-scenes`).
- [ ] **Step 3:** Implement `tests/railbow-test/control.lua` to the behaviour above.
- [ ] **Step 4:** `tests/run.sh scene` → PASS; `tests/run_all.sh` → `all passed` (the new control.lua runs in every scenario); lint → `0 problems`.
- [ ] **Step 5:** Commit when asked.

### Task 4: Regeneration, scripts, docs

**Files:**
- Rewrite: `tests/railbow-test/scenarios/portal/control.lua` (the hand-written scenes go)
- Create: `tests/scenes.sh`
- Modify: `tests/look.sh`
- Modify: `docs/DEVELOPMENT.md`, `docs/ROADMAP.md`

**Interfaces:**
- Consumes: `scene.build`, `scene.replay`, the scene table, `dev("parse_preset")`, `dev("click")`.
- Produces:
  - `tests/scenes.sh link` — symlinks `tests/railbow-test` into `$(dirname $FACTORIO)/../../mods/railbow-test` (so the recording world can enable it).
  - `tests/scenes.sh pull [script-output dir]` — copies `railbow-scenes/*.{lua,json}` (default dir `~/Games/factorio/script-output`) into `tests/railbow-test/scenes/`, regenerates `list.lua` (`return {"name", ...}` sorted).
  - `tests/look.sh portal` — groups `scenes/*.json` by `(scale, mods)` (python3), and per group runs the game with `custom-ui-scale` = scale and the group's mods enabled: base/elevated-rails/quality/space-age from the data folder, RailBow and railbow-test from the repo, others linked from the developer's mods folder (`<name>_<version>.zip`, or a folder whose `info.json` version matches); a missing one → `skipped <scene>: <mod> <version> not found`, other groups still run. Env `LOOK_SCENES` (names, comma-separated) tells the scenario which scenes this run shoots. Outputs `portal-<name>.png`.
  - Portal scenario: for each scene named in the list and in this run: the player's `display_scale` must equal the scene's (else `look-error`); `scene.build` on the scene's `area`; per selection `scene.replay` then wait for an empty queue; set the tool (presets parsed, hidden flags, `selected_preset`); open the recorded windows (`railbow_button`, `preset_manager_button`, `preset_export`/`preset_import` per `mode`, `settings_button`, `clear_filters_button`) and set their `location`; lay `tiles_after`; `surface.daytime`, `freeze_daytime = true`, `show_clouds = false`; HUD hidden; character teleported out of the picture; wait 120 ticks; `take_screenshot{position, zoom, resolution, show_gui = true}`; wait 60; close the windows. `look-done` at the end, `look-error` on any failure.
  - How the scenario learns `LOOK_SCENES`: `look.sh` writes `tests/railbow-test/scenes/run.lua` (`return {"a","b"}`, git-ignored) before each run.

- [ ] **Step 1:** Make a scene to regenerate: `WORKDIR=$SCRATCH/scene tests/run.sh scene`, then `tests/scenes.sh pull $SCRATCH/scene/write/script-output` → `tests/railbow-test/scenes/test-scene.lua`, `.json`, `list.lua` exist.
- [ ] **Step 2:** `tests/run_all.sh` → `all passed`; then `tests/look.sh portal` → prints `portal-test-scene.png`; look at it: the scene's track, RailBow's tiles, no HUD. Also record one scene with a window moved near the bottom-right corner (by hand in `look`, or by editing a scene's `windows`) and check it lands there; if the minimised game window's size shifts it, have `look.sh` size the window (spec: "left to the builder").
- [ ] **Step 3:** Edit `test-scene.json` to name a mod that doesn't exist; `tests/look.sh portal` → `skipped test-scene: ...`, exit 0. Restore it.
- [ ] **Step 4:** Remove the test scene from `scenes/` (the developer records the real ones). `.gitignore`: `tests/railbow-test/scenes/run.lua`.
- [ ] **Step 5:** `docs/DEVELOPMENT.md`: replace the `look.sh portal` paragraph with the workflow (link, enable railbow-test, `/freeze-world`, selections, `/reset-world`, `/record-shot`, `scenes.sh pull`, `look.sh portal`) and the `scene` test in the scenario list. `docs/ROADMAP.md`: "update screenshots" becomes "record the portal scenes (`/record-shot`), then copy the pictures to `mod-portal/images`".
- [ ] **Step 6:** Lint → `0 problems`. Commit when asked.
