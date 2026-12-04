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
- swap the sides of a preset, by clicking on the direcion of travel element, flip it upside down
- make user settings window
  - move the cover tiles priority list to it
  - move the instant build toggle to it, and make it a debug only option, not in the final release
- move the cover priority list to settings open
- Tree, rock, and cliff clearing, with explicit user configurable deconstruction planner style fileters on prototypes, or just a blanketed toggle to clear all cliffs, rocks and/or trees.
- update screenshots

## Later

- The mod itself: whatever comes out of the work on it. Seen while adding the
  tests, left as they were:
  - `tooltips.railbow-switch` and `captions.railbow-switch` aren't used.
  - Since the work budget: the old per tick settings' names and descriptions
    (`railbow-rail-calculations-per-tick`, `railbow-tile-calculations-per-tick`)
    and `railbow-status.waiting` aren't used.
- The portal page: screenshots of the current GUI (the configuration window,
  the preset manager), for the guide in `mod-portal/description.md`.
