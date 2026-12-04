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
