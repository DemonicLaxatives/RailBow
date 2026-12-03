# RailBow

A Factorio mod: a selection tool that lays tiles around rails in patterns you
set up, one tile per distance on each side of the track.

**Using the mod:** see [mod-portal/description.md](mod-portal/description.md), the
player's guide. It is also the mod portal page.

This README is for working on the mod.

## Repository

```
info.json, control.lua, data.lua, ...   the mod (see docs/DEVELOPMENT.md, Layout)
scripts/          runtime code: selection, calculation queue, tile masks, GUI
prototypes/       the selection tool, its shortcut and custom input
locale/en/        texts; every key commented (see docs/DEVELOPMENT.md, Locale)
migrations/       save upgrades
graphics/         icons
python_scripts/   the notebook that generates scripts/masks/
docs/             DEVELOPMENT.md (how it's laid out), ROADMAP.md (what's next)
mod-portal/       the mod portal page: description, FAQ, summary, images (with
                  their order and portal ids)
pyproject.toml    pins the release tooling, fmr (factorio-mod-release), and its settings
.github/          release and portal workflows
.vscode/          tasks: run the game, bump the version, push portal and release tags
```

[CLAUDE.md](CLAUDE.md) holds project rules for AI assistants (and people).

## Running it

Link or copy the repository into your Factorio mods folder as `RailBow` and
enable it. The VS Code task "Run Factorio" (Ctrl+Shift+B) starts the game from
`~/Games/factorio/bin/x64/factorio`; change `FACTORIO` in `.vscode/tasks.json` if
yours is elsewhere. The repository files (`docs/`, `mod-portal/`,
`python_scripts/`, `pyproject.toml`, `CLAUDE.md`, ...) don't belong in a release
zip, and `.gitattributes` keeps them out.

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
validates the zip, makes a GitHub release with the changelog section as notes,
and uploads the zip to the mod portal.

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
