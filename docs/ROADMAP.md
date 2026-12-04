# RailBow roadmap

What's left to do. Done work isn't listed: the git history has it.

## Release tooling (set up, not yet used)

1. Review the locale comments (`locale/en/RailBow.cfg`) and remove their
   `[unreviewed]` markers: a release stops while any are left.
2. First release with the new workflow: `uv run fmr bump --version X.Y.Z`, commit,
   `uv run fmr tag release` (see README.md, Releasing). The changelog's top
   section already holds the Naked Rails support and the signals-only crash fix.

## Features and work to be done

- GUI refinements
  - make it look just generally nicer
- tile builds go into the undo/redo bucket as a single item per job
- improve the mod description
- null-tile prototype, our own tile handled differently, used to mark existing tiles for deconstruction if it's chosen.
- automatic cover selection (landfill/foundation/ice) see bezerio for how to determine it, add player settings for player set cover prefrence order
  - keep the current selection as normal behaviour
  - shift + select force build equivalent
  - ctrl + shift + select super force build equivalent (evaluate whether we even need it for tile building)
- built in presets
  - if https://mods.factorio.com/mod/color-coding is installed - add raibows, (will need to mark it as an optional dependacy)
- swap the sides of a preset, by clicking on the direcion of travel element, flip it upside down
- Tree, rock, and cliff clearing, with explicit user configurable deconstruction planner style fileters on prototypes.

## Later

- The mod itself: whatever comes out of the work on it. Seen while adding the
  tests, left as they were:
  - `tooltips.railbow-switch` and `captions.railbow-switch` aren't used.
  - Since the work budget: the old per tick settings' names and descriptions
    (`railbow-rail-calculations-per-tick`, `railbow-tile-calculations-per-tick`)
    and `railbow-status.waiting` aren't used.
- The portal page: a player's guide in `mod-portal/description.md` (it's the
  short text from before for now), screenshots of the current GUI.
