# Clear decoratives: design

**Why:** laying tiles removes most decoratives, but some (bushes, dry grass, sand
decals) stay on top of the new floor, as the portal pictures show.

**What:** a per-preset "Clear decoratives" toggle beside "Clear trees, rocks and
cliffs", with its own filters window. On, a selection deletes the decoratives on
the tiles the preset lays (the null tile's places included), at selection time,
with ghosts as with instant build. Decoratives can't be deconstructed or undone:
Ctrl+Z doesn't bring them back.

**Approaches:** (A, picked) its own toggle, setting and window; (B) a part of the
clear filters window sharing its blacklist/whitelist: one long window and one
list setting for both; (C) no toggle of its own, rejected (the request is a
toggle).

**Decided:**
- Preset field `decoratives` (RailBowClearDecoratives): `on`, `list`
  (blacklist/whitelist), `decoratives` (names). Default: off, empty blacklist
  (on, it clears everything). Copied, exported and imported like `clear`;
  unknown names dropped on import.
- Filters window ("Decorative filters"): the list drop-down, then a section per
  planet, each a grid of decorative buttons. Planets come from the prototypes at
  run time: every space location whose map generation places decoratives, in
  prototype order, so a mod's planet gets its section. A decorative placed on
  several planets is in each of their sections; decoratives no planet places go
  under "Other". Sections are headings, without checkboxes.
- The window opens where the clear filters window does; opening one closes the
  other.
- Not hardcoded: the DLC's planets.

**Left to the builder:** the button sprite (a base decorative), the locale texts.
