-- The null tile: picked like a tile in the configuration window, it takes away
-- the floor at that distance instead of laying one (scripts/calculator.lua:
-- marked for deconstruction, or with instant build the ground underneath put
-- back). It's never placed itself. Its hidden item makes it blueprintable, as
-- the tile pickers ask (filter "blueprintable"), so they offer it.
local NAME = "railbow-null-tile"
local ICON = "__base__/graphics/icons/deconstruction-planner.png"

local tile = table.deepcopy(data.raw.tile["lab-dark-1"])
tile.name = NAME
tile.icon, tile.icon_size = ICON, 64
tile.order = "z[railbow]"
tile.hidden = false
tile.hidden_in_factoriopedia = true
tile.minable = nil
tile.autoplace = nil

data:extend({
    tile,
    {
        type = "item",
        name = NAME,
        icon = ICON,
        icon_size = 64,
        stack_size = 1,
        hidden = true,
        place_as_tile = { result = NAME, condition_size = 1, condition = { layers = {} } },
    },
})
