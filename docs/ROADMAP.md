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
  - loading bar
  - Bezerio style preset manager
  - make it look just generally nicer
  - move all the text a player sees into locale, like it should be.
- more tile weighting methods.
- cost based jobs
- bezerio style preset import/export workflow
- tile builds go into the undo/redo bucket as a single item per job
- clean up python_scripts, transfer the work to a .py file, rather than keep a bulky .ipynb around
- improve the mod description

## Later

- The mod itself: whatever comes out of the work on it. Seen while adding the
  tests, left as they were:
  - The messages printed to the player (invalid import string, invalid tile,
    "You can't delete the last preset.") are English text in the code, not
    locale keys.
  - The selection tool's alt-select (shift + drag) is set up in the prototype
    but does nothing.
  - `tooltips.railbow-switch` and `captions.railbow-switch` aren't used.
- The portal page: a player's guide in `mod-portal/description.md` (it's the
  short text from before for now), screenshots of the current GUI.
