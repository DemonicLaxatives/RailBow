# RailBow

A Factorio mod: a selection tool that lays tiles around rails in patterns you
set up, one tile per distance on each side of the track.

**Using the mod:** see [mod-portal/description.md](mod-portal/description.md), the
player's guide. It is also the mod portal page.

This README is for working on the mod.

## Repository

```
info.json, control.lua, data.lua, ...   the mod (see docs/DEVELOPMENT.md, Layout)
scripts/          runtime code: selection, calculation queue, tile pattern and masks,
                  presets, GUI
prototypes/       the selection tool, its shortcut and custom input
locale/en/        texts; every key commented (see docs/DEVELOPMENT.md, Locale)
migrations/       save upgrades
graphics/         icons
python_scripts/   masks.py, which generates scripts/masks/
tests/            unit tests (plain Lua), game test scenarios, lint
docs/             DEVELOPMENT.md (how it works, testing), ROADMAP.md (what's next)
mod-portal/       the mod portal page: description, FAQ, summary, images (with
                  their order and portal ids)
pyproject.toml    pins the release tooling, fmr (factorio-mod-release), and its settings
.github/          CI, release and portal workflows
.vscode/          tasks: run the game, the tests, bump the version, push portal and
                  release tags
```

[CLAUDE.md](CLAUDE.md) holds project rules for AI assistants (and people).

## Running it

Link or copy the repository into your Factorio mods folder as `RailBow` and
enable it. The VS Code task "Run Factorio" (Ctrl+Shift+B) starts the game from
`~/Games/factorio/bin/x64/factorio`; change `FACTORIO` in `.vscode/tasks.json` if
yours is elsewhere. The repository files (`tests/`, `docs/`, `mod-portal/`,
`python_scripts/`, `pyproject.toml`, `CLAUDE.md`, ...) don't belong in a release
zip, and `.gitattributes` keeps them out.

## Tests

```sh
tests/unit/run_all.sh            # unit tests: plain Lua 5.4, no game needed
tests/run.sh <scenario> [mods]   # one game scenario headless (smoke, gui, build,
                                 # tracks; mods: elevated-rails quality space-age;
                                 # tracks needs elevated-rails)
tests/run_all.sh                 # everything: unit tests, every scenario (some also
                                 # with the DLC), the save migration test
tests/look.sh                    # not a test: RailBow's windows in the game, as a screenshot
tests/methods.sh                 # not a test: the modes on the same tracks, drawn side by side
tests/lint/check.sh              # type check with the Lua language server and the API stubs
python3 tests/lint/locale_keys.py   # every locale key the code names exists
uv run --group masks pytest tests/lint  # the lint scripts' tests, the masks up to date
```

CI (`.github/workflows/ci.yml`) runs the unit tests, the lint and the Python tests
on pushes to `main` and on pull requests. For the lint locally: `LUALS=` the
`lua-language-server` binary (the VS Code extension has one), `LUALS_LIBRARY=` a
folder made with `npx factoriomod-debug luals-addon --online 2.1.25 <folder>` (the
VS Code task finds both on its own).

The game tests need a local Factorio 2.1 (`FACTORIO=/path/to/bin/x64/factorio`,
default `~/Games/factorio/bin/x64/factorio`) and run in a throwaway config and mod
folder, so they don't touch your game. See docs/DEVELOPMENT.md, Testing, for what
each test checks and how to add one.

## Releasing

Releases and the mod portal page are done with `fmr`, from
[factorio-mod-release](https://github.com/DemonicLaxatives/factorio-mod-release)
(its README has the details). `pyproject.toml` pins its version (`uv sync` installs
it) and holds RailBow's settings: no locale comment may still be `[unreviewed]`.

1. Put the release's changes in `changelog.txt` under the top section, which
   stays `Version: 0.0.0` while unreleased.
2. `uv run fmr bump --version X.Y.Z`: sets the version in `info.json` and on that
   section, with today's date (fails if the changelog isn't ready).
3. Commit, then `uv run fmr tag release [X.Y.Z]`: validates, pushes the branch,
   then tags HEAD `vX.Y.Z` and pushes the tag.

The VS Code tasks "Release: bump version" and "Release: push release tag" do
steps 2 and 3.

The release workflow (`.github/workflows/release.yml`) then validates the tag and
the repository, builds `RailBow_X.Y.Z.zip` (`git archive`, leaving out what
`.gitattributes` marks `export-ignore`; the same bytes locally and in CI),
validates the zip, runs the unit tests and the lint on the unpacked zip, makes a
GitHub release with the changelog section as notes, and uploads the zip to the
mod portal. Run `tests/run_all.sh` before tagging: the game tests stay local.

To try it locally: `uv run fmr package --out dist` and
`uv run fmr validate --tag vX.Y.Z --zip dist/RailBow_X.Y.Z.zip`.

## The mod portal page

`mod-portal/` is the page's one source of truth: `summary.txt`, `description.md`,
`faq.md`, and `images/` (shown in the order of `images/order.txt`; videos stay
out of it and are linked in this repository). `uv run fmr tag portal [name]` (or
the task "Release: push portal tag") pushes a tag `portal-<name>` (default:
today's date), and `.github/workflows/portal.yml` brings the page in line,
between releases too: images (their portal ids are committed back to
`images/mod-portal-ids.json`), then the texts that differ.
`uv run fmr images --dry-run` and `uv run fmr details --dry-run` show what would
change (any non-empty `FACTORIO_API_KEY` will do).

The repository secret `FACTORIO_API_KEY` needs "ModPortal: Edit Mods" for the
page and "ModPortal: Upload Mods" for releases: one secret with both.

## License

MIT, see [LICENSE](LICENSE).
