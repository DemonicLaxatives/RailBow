# RailBow roadmap

What's left to do. Done work isn't listed: the git history has it.

## Release tooling (set up, not yet used)

1. Review the locale comments (`locale/en/RailBow.cfg`) and remove their
   `[unreviewed]` markers: a release stops while any are left.
2. First release with the new workflow: `uv run fmr bump --version X.Y.Z`, commit,
   `uv run fmr tag release` (see README.md, Releasing). The changelog's top
   section already holds the Naked Rails support and the signals-only crash fix.

## Later

- Tests: unit tests, game scenarios and lint, as in Bézierio, with a CI workflow
  and the tests run on the unpacked zip in the release workflow.
- The mod itself: updating to Factorio 2.1 (`info.json` says 2.0), and whatever
  comes out of the work on it.
- The portal page: a player's guide in `mod-portal/description.md` (it's the
  short text from before for now), screenshots of the current GUI.
