# RailBow: project rules

Developer notes: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md). Plans: [docs/ROADMAP.md](docs/ROADMAP.md).

- **Locale:** every key in `locale/en/RailBow.cfg` has a `;` comment right above
  it saying which element it's for and what that element does, ending in
  `[unreviewed]` until a human has checked it. Add one for each new key, and mark
  it `[unreviewed]` again when an element's behaviour changes (see
  DEVELOPMENT.md, Locale). Don't change the actual contents of the locale, just add comments, only when creating a new one, give it content.
- **Mod portal page:** `mod-portal/` is its one source of truth. Change the page
  there, never on the portal itself (the next `portal-*` tag would overwrite it).
- **Changelog:** unreleased changes go under the top section of `changelog.txt`,
  which stays `Version: 0.0.0` until `fmr bump` (see README.md, Releasing).
