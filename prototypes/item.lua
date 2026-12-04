-- The selection tool selects rails and rail signals by type, so other mods' rails
-- (Naked Rails, ...) are selected too. The rail types are those with a mask
-- (scripts/masks/masks.lua); the elevated ones only exist with elevated-rails.
local filter = {
    "curved-rail-a",
    "curved-rail-b",
    "straight-rail",
    "half-diagonal-rail",
    "elevated-curved-rail-a",
    "elevated-curved-rail-b",
    "elevated-straight-rail",
    "elevated-half-diagonal-rail",
    "rail-ramp",
    "rail-signal",
    "rail-chain-signal",
}

data:extend({
  {
    type = "selection-tool",
    name = "railbow-selection-tool",
    icon = "__RailBow__/graphics/railbow-selection-tool.png",
    icon_size = 64,
    select = {
      border_color = { r = 1, g = 0.5, b = 0 },
      cursor_box_type = "train-visualization",
      mode = "any-entity",
      entity_type_filters = filter
    },

    -- (shift + drag: a force selection, cover laid where the ground can't take a tile)
    alt_select = {
      border_color = { r = 1, g = 0.8, b = 0 },
      cursor_box_type = "train-visualization",
      mode = "any-entity",
      entity_type_filters = filter
    },

    stack_size = 1,
    flags = {"hide-from-bonus-gui", "only-in-cursor", "not-stackable"},
  }
})
