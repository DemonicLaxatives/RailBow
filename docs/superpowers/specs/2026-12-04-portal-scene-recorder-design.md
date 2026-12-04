# Portal scene recorder: design

## Why

The mod portal's screenshots (`mod-portal/images`) should show the current mod,
and be rebuilt after every change to it without setting the scenes up again.
Today they come from `tests/railbow-test/scenarios/portal/control.lua`, where
each scene (rails, signals, presets, framing) is written by hand in Lua: slow to
make, and hard to make look good. The developer wants to set scenes up by
playing, the way they'd want them to look, and lock them in.

Start ad hoc, inside the RailBow repo and its test mod. Generalising it into a
tool other mods could use is a later step, not part of this.

## Goals

- Scenes set up in a normal game: make a world, set up or import presets, build
  rails, use the RailBow selection tool (several times, different presets for
  different parts, shift + drag too), then frame the picture and place the
  windows on screen.
- The picture is what the developer sees ("what you see is the picture"): the
  camera position and zoom, the RailBow windows where they were dragged, the
  developer's resolution and UI scale. No numbers typed in.
- Locking a scene in stores what's needed to rebuild it, and the RailBow
  selections are replayed through the current mod when the pictures are
  regenerated, so changes to the mod show up in them.
- A scene's file holds only the part of the world in the picture, so it stays
  small however large the world is.
- In the picture, the only UI is RailBow's: the game's HUD is hidden.
- Whatever is built after `/freeze-world` (a train parked on the new tiles,
  lamps by the track, a rail extended between two selections) is in the picture
  too.
- Scenes can be recorded with any mods on; regeneration turns on the same ones.

## Non-goals

- Recreating how the rails were built: only the state before the first RailBow
  selection matters.
- A tool for other mods (later).
- Copying the pictures into `mod-portal/images` (the developer does that, as
  today).
- Anything in the released mod: all of it lives in the test mod and `tests/`.

## Anti-goals

- Scene files that grow with the world (a save file per scene).
- Typing coordinates, zoom levels or pixel positions.
- A game window that pops up fullscreen or stops on a dialog while regenerating
  (`tests/look.sh` already runs it windowed, minimised, and stops on Lua errors).

## Approaches

1. **A scene file that rebuilds the world (picked).** The ground and buildings
   inside the picture are saved, the selections and shot recorded, and a
   scenario rebuilds and replays them.
2. A save file per scene, replaying only the selections: simplest, but a save
   holds the whole explored map, so it grows without limit.
3. Recording everything the developer does from the first rail: the build order
   doesn't matter to them, and it would break whenever building changes.

Picture definition: "what you see is the picture" (picked) over dragging a frame
on the map, which makes placing the windows relative to the frame awkward.

Resolution: the developer's own resolution and UI scale, stored per scene, so
the picture matches their screen exactly (picked), over a fixed 1920×1080 at
1.25 with converted zoom and window positions. They'll rarely change it, but
scenes at different scales must keep working.

## The workflow

```
(a world with the railbow-test mod enabled; it adds the commands)
/freeze-world            copy the ground around the camera, before RailBow
  ... RailBow selections, any number, any presets, shift + drag ...
/record-shot <name>      the camera, the open windows, a preview picture;
                         writes the scene to script-output
tests/scenes.sh pull     copy the recorded scenes into the repo
tests/look.sh portal     rebuild every scene with the current mod, shoot each
```

- `/freeze-world` copies the world (tiles, entities, decoratives) around the
  current view onto a hidden surface and starts recording selections. Running it
  again replaces the copy and forgets the selections.
- `/reset-world` puts the frozen copy back over the real world and forgets the
  selections: the way to undo and try again.
- `/record-shot <name>` ends the scene: it writes the scene file and takes a
  preview screenshot with the same settings the regeneration will use. A later
  scene with the same name replaces it.
- One world can hold several scenes, one after another (freeze, selections,
  shot).

## What a scene holds

A Lua file returning a table (the scenario `require`s it; no parser):

- `resolution`, `scale`: the developer's `display_resolution` and
  `display_scale` at the shot.
- `daytime`: the surface's `daytime` at the shot (decided by the developer);
  regeneration sets it and freezes it (`freeze_daytime`).
- `camera`: `player.position` (the camera, in remote view too) and
  `player.zoom`.
- `area`: the map area the picture covers (from the camera, zoom and
  resolution: 32 pixels a tile at zoom 1), widened to take in every selected
  entity, plus a margin of 16 tiles (my call: more than a preset's 10 tiles,
  and the nearby rails and signals that decide which way trains go, so the
  sides don't swap at the edges), cut from the frozen copy. It still doesn't
  grow with the world.
- `tiles`: every tile in `area` (name per position), with hidden tiles where
  there are any.
- `mods`: the active mods and their versions (`script.active_mods`).
- `blueprint`: the player-built entities in `area` at the shot (not at the
  freeze, so whatever was built after it comes along, trains included), as a
  blueprint string, so their settings come along.
- `natural`: trees, rocks, cliffs (name, position, cliff orientation) and
  decoratives (name, position, amount) in `area`, from the frozen copy.
- `tiles_after`: tiles the player placed after the freeze (from the build
  events while recording), in order, laid over the result after the replay.
- `selections`, in order: the entities selected (name, position, direction),
  whether it was a shift + drag, and the preset used, as an exchange string
  (stable across mod versions: 1.2.5 strings still import).
- `presets`: the whole preset list at the shot (exchange strings, names, hidden
  flags) and the selected one, so the window and the preset manager show what
  they showed.
- `windows`: each open RailBow window on `player.gui.screen` and its
  `location`.

## Regeneration

The `portal` scenario, given the scene list (written by `tests/scenes.sh pull`),
for each scene: on fresh ground, lay the tiles, place the natural entities and
decoratives, build the blueprint at once (so rails built after the freeze are
there when a selection needs them); then for each selection set the
preset and replay it through RailBow's real handler (`dev.select`, with the
recorded `alt`), waiting for the queue to empty; then set the presets, open the
recorded windows (clicks through `dev`), move them to their locations, hide the
HUD (`game_view_settings`), lay `tiles_after`, and take the screenshot at the scene's camera, zoom
and resolution (`portal-<name>.png`). Instant build (cheat mode) is used, as
now.

`tests/look.sh portal` runs the game once per UI scale and mod set among the
scenes, with `custom-ui-scale` set to it and the scene's mods turned on: RailBow
and railbow-test linked from the repo, the rest from the developer's mods
folder (`~/Games/factorio/mods`, from `$FACTORIO`). A mod missing there, or at
another version, is reported and that scene skipped.

The hand-written scenes in the `portal` scenario are removed; the developer
re-records the five current ones.

## Constraints

- Mods can only write to `script-output`, so the scenes are copied into the
  repo by a script. The developer plays the install `look.sh` uses
  (`~/Games/factorio`, a zip install whose write data is its own folder), so
  that's `~/Games/factorio/script-output` (from `$FACTORIO`, as `look.sh`).
- The recorder runs in the test mod, whose `dev.lua` hooks RailBow loads only
  while railbow-test is active (and which isn't shipped). It reads RailBow's
  presets through the `railbow-dev` remote interface (`tool`, `set_tool`).
- RailBow's own selection handler and the recorder both listen for the
  selection events; the recorder reads the selected preset at that moment,
  which is the one RailBow used.
- The game can't change the UI scale while running; the screenshot's resolution
  is a `take_screenshot` parameter.

## Decided by the developer

- What you see is the picture; at their resolution and UI scale.
- The scene records its mods and regeneration turns them on (over a fixed mod
  set).
- Building after the freeze is part of the picture.
- The time of day at the shot is recorded and used.

## Calls I made (check these)

- The frozen area is around the current view at `/freeze-world`: the view
  plus one view's width and height of margin on each side. `/record-shot`
  refuses a picture that isn't inside it. (Freezing around everything built
  could be huge in a world with a factory.)
- `/reset-world` for undoing, added to the commands you named.
- The player's character isn't in the pictures.
- Built entities are taken from the world at the shot and built before the
  replay; tiles the player places after the freeze are laid after it. Removing
  something after the freeze (a rail a selection used, a tree by hand) isn't
  tracked: the recorder warns if a selected entity is gone at the shot.
- No clouds, as now.
- Recorded scenes go to `tests/railbow-test/scenes/<name>.lua`, with a
  generated `list.lua`.

## Left to the builder

- How the hidden surface is made (no map generation) and kept between
  `/freeze-world` and `/record-shot`; how the copy is made (`clone_area`).
- How exchange strings are made and imported through the dev hooks (the export
  and import windows, or a hook).
- How the blueprint is built at once (ghosts revived, or entities created from
  it).
- Whether the game window must be at least the shot's resolution for the
  windows to land where recorded (check first; `look.sh` can size the window if
  needed).
- The checks: a test that a recorded scene file rebuilds (tiles, entities, a
  selection replayed) headless, without the screenshot.
