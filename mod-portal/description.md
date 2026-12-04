# RailBow

Select your rails and RailBow lays tiles alongside them: rainbows, hazard stripes, stone paths, whatever you put together from up to ten tiles on each side. It follows every straight, curve, diagonal and ramp, knows which way your trains go, and works on any amount of track in the background.

## Rainbow roads
![Rainbow tiles along a straight track](images/rainbow-straight.png "Rainbow straight")

![Rainbow tiles following a curve](images/rainbow-curve.png "Rainbow curve")

## Crossings that know their sides
![A crossing with a flag pattern](images/flag-crossing.png "Flag crossing")

![A crossing in red and white](images/red-white-crossing.png "Red and white crossing")

## Or keep it simple
![Stone paths along the tracks](images/stone-paths.png "Stone paths")

## Any amount of track
![A figure-eight railway](images/figure-eight.png "Figure eight")

![An interchange](images/interchange.png "Interchange")

## What it does

- **A tile for every distance** from the rail, 1 to 10, on each side: leave gaps, mirror the sides, or make them different. "Remove tiles" takes away the floor at a distance instead.
- **Sides of travel:** signals in your selection say which way trains go, so the left and right of travel get their own tiles. Track trains take both ways gets the right side's tiles on both sides.
- **Where sides meet** (one-way tracks side by side, crossings): the nearest rail's side, or the left or the right side laid over the other for straight seams.
- **Presets:** as many as you like, picked from a drop-down, managed in a list; new players start with a few (Rainbow, Port and starboard, Hazard edges, Stone path, and RailBow and rainbows of coloured concrete and stone path with [Color Coding](https://mods.factorio.com/mod/color-coding)); shared as exchange strings, or as blueprints (one preset, or all of them in a book).
- **Ghosts or instant:** tile ghosts for your robots, or, in cheat mode, the map editor or god mode, tiles set at once. Ghosts only go where they're needed.
- **One undo step** per selection, however big.
- **Smooth:** the work is spread over ticks within a budget ("Work per tick", a map setting), shared fairly between players; a small selection is done at once. The window shows how far yours has got.
- **Every rail:** straight, curved, half-diagonal, elevated rails and ramps (with Elevated Rails), and other mods' rails, such as Naked Rails.

## How to use

1. **Open the configuration window** with the RailBow button at the top left.

2. **Pick the tiles.** The row of pickers is the rail seen from above, trains going up: the arrow in the middle is the rail, the pickers left of it the tiles left of travel, those on the right the tiles right of travel, numbered by their distance from the rail.

    - click a picker to choose its tile;
    - right click clears it;
    - Shift + right click copies its tile, Shift + left click pastes it;
    - click it holding a deconstruction planner for "Remove tiles": the floor at that distance is taken away;
    - click the arrow to swap the sides.

    "Where sides meet" below the pickers decides what happens where one rail's left side meets another's right.

    **Clear trees, rocks and cliffs** below it marks those on the preset's tiles for deconstruction. The tree button beside it opens its filters, every tree, rock and cliff in the game under its kind: tick the kinds, then press the ones to spare (blacklist; none pressed, it clears everything) or the only ones to clear (whitelist). Cliffs need cliff explosives.

3. **Presets** are in the bar at the top: the drop-down switches between them, and the buttons add, rename, copy and delete. The list button opens the preset manager, to reorder them, hide the ones you don't use from the drop-down (the eye) and put them all in a blueprint book.

4. **Get the selection tool** from the shortcut bar, or bind a key to "Get RailBow selection tool" in the controls settings.

5. **Select rails** by dragging over them. Include the rail signals to tell RailBow which way trains go; without signals, the track counts as two-way. **Shift + drag** to also lay cover (landfill, foundation, ...) first where the ground can't take a tile, such as water.

## Sharing presets

- **Exchange string:** the export button shows the selected preset's string to copy; the import button takes one to paste.
- **Blueprint:** "Export as blueprint" in the export window puts the selected preset in your cursor as a blueprint: a rail, a signal for the direction of travel, and the tiles around them. The preset manager's book button puts every preset in a blueprint book.
- **Importing a blueprint:** hold it (or the book, from your inventory or the blueprint library) and click the import button: its presets are added at once.

## Settings

- **Work per tick** (map): how much RailBow does each tick. Higher is faster, but can cause lag.
- **Cover tiles** (the settings window: the gear in the configuration window's title bar): which cover shift + drag lays, tried from left to right. Left empty, each ground gets its own (landfill on water, ...).

In cheat mode, the map editor and god mode, tiles are set at once instead of placed as ghosts.
