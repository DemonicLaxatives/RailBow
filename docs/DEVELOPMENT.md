# RailBow: developer notes

## Layout

```
info.json, changelog.txt, thumbnail.png, LICENSE   what the game and the portal read
settings.lua            mod settings: rail and tile calculations per tick (map),
                        instant build (per player)
data.lua                loads prototypes/
prototypes/             the selection tool (item.lua: which rails and signals it
                        selects, with elevated-rails and naked-rails-f2 when present),
                        its shortcut and its custom input
control.lua             storage per player (presets, selected and opened preset),
                        the mod-gui button, event wiring
scripts/selection.lua   a selection becomes a queued calculation
scripts/calculator.lua  works through the queue a few rails and tiles per tick
                        (the two settings), then sets tiles or builds them as ghosts
scripts/direction.lua   rail directions (adapted from Train Signal Visualizer, MIT)
scripts/masks/          per rail type, the tiles around it at each distance; generated
                        by python_scripts/RailBowMasks.ipynb, not edited by hand
scripts/gui*.lua        the configuration window: layout, elements, click handlers
scripts/shortcut.lua    the shortcut and custom input put the tool in the cursor
migrations/             save upgrades
locale/en/              texts; every key commented (see Locale)
graphics/               icons (the .kra source stays out of the zip)
python_scripts/         the mask generator notebook (not in the zip)
mod-portal/             the mod portal page (see README.md, The mod portal page)
```

What goes into the release zip is everything `git archive` takes, less what
`.gitattributes` marks `export-ignore`. A new repository-only file or folder
needs a line there; `fmr validate --zip` fails if one gets in.

## Locale

All texts are in `locale/en/RailBow.cfg`. **Every key has a comment line (`;`)
right above it**: which element it's for (window, section, widget) and what that
element does, plus what `__1__`, `__2__` stand for. Comments end in
`[unreviewed]` until a human has checked the comment and the text; they remove
the marker then. A release stops while any marker is left (`pyproject.toml`,
`[tool.factorio-mod-release.review]`).

When adding a key: write its comment, marked `[unreviewed]`. When changing what
an element does, update the comment and mark it `[unreviewed]` again.

Shortcuts are written as the player's own bindings, never as fixed keys:
`__CONTROL__railbow-get-selection-tool__` (the mod's custom input),
`__CONTROL__toggle-menu__` (the game's controls), so they stay right when
rebound.

Two keys, `tooltips.railbow-switch` and `captions.railbow-switch`, aren't used by
the code at present; their comments say so.
