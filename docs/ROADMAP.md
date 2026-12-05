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
- update screenshots: record the portal scenes (see DEVELOPMENT.md, Portal
  pictures), then copy the pictures to `mod-portal/images`
- fix: some of the presets with refined concrete have a weird version of the tile, which crashes lua if used as ghost, and if built instantly is un-deconstructable
  ```
  The mod RailBow (1.2.5) caused a non-recoverable error.
  Please report this error to the mod author.

  Error while running event RailBow::on_tick (ID 0)
  green-refined-concrete can not be part a tile ghost.
  stack traceback:
    [C]: in function 'can_place_entity'
    __RailBow__/scripts/calculator.lua:162: in function 'lay'
    __RailBow__/scripts/calculator.lua:202: in function 'step'
    __RailBow__/scripts/progress.lua:36: in function 'share'
    __RailBow__/scripts/calculator.lua:211: in function 'handler'
    __core__/lualib/event_handler.lua:72: in function <__core__/lualib/event_handler.lua:70>
  ```
- add a toggle to clear decoratives, add a detailed filter for them just like for trees and rocks, if possible split the decoratives into some sections, so they're all not in a big pile, maybe by surface they spawn on, or if they have some internal categories of their own - could use that.

## Later

- The mod itself: whatever comes out of the work on it. Seen while adding the
  tests, left as they were:
  - `tooltips.railbow-switch` and `captions.railbow-switch` aren't used.
  - Since the work budget: the old per tick settings' names and descriptions
    (`railbow-rail-calculations-per-tick`, `railbow-tile-calculations-per-tick`)
    and `railbow-status.waiting` aren't used.
  - Since the settings window: the old "Cover tiles" setting's description
    (`settings-description.railbow-cover-tiles`) isn't used.
- The portal page: screenshots of the current GUI (the configuration window,
  the preset manager), for the guide in `mod-portal/description.md`.
