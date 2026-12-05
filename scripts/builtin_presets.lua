--- The presets every new player gets after "Default" (presets.new_tool), named
--- from the locale (railbow-preset-name.<key>; `name` is the English, until the
--- translation comes). One whose tiles a game doesn't all have is left out: the
--- color-coding ones without that mod (its tiles are <kind>-<colour>). (The base
--- game's coloured refined concrete, <colour>-refined-concrete, isn't used: no
--- item places it.)
---
--- No game access: the unit tests load this.

--- The same tiles on both sides.
--- @param list string[]  # by distance, from 1
local function both(list)
    local t = {}
    for d, name in ipairs(list) do t[d], t[-d] = name, name end
    return t
end

local RAINBOW = { "red", "orange", "yellow", "green", "cyan", "blue", "purple" }
--- @param format string  # the tile name, %s for the colour
local function rainbow(format)
    local list = {}
    for i, colour in ipairs(RAINBOW) do list[i] = format:format(colour) end
    return both(list)
end

--- @type {key: string, name: string, tiles: table<integer, string>}[]
return {
    -- (with color-coding)
    { key = "rainbow", name = "Rainbow", tiles = rainbow("refined-concrete-%s") },
    {
        key = "port-and-starboard",
        name = "Port and starboard",
        tiles = {
            [-1] = "refined-concrete-red", [-2] = "refined-concrete-red", [-3] = "refined-concrete-red",
            [1] = "refined-concrete-green", [2] = "refined-concrete-green", [3] = "refined-concrete-green",
        },
    },
    {
        key = "hazard-edges",
        name = "Hazard edges",
        tiles = {
            [-1] = "refined-concrete", [-2] = "refined-concrete", [-3] = "refined-hazard-concrete-left",
            [1] = "refined-concrete", [2] = "refined-concrete", [3] = "refined-hazard-concrete-right",
        },
    },
    -- (base game)
    { key = "stone-path", name = "Stone path", tiles = both({ "stone-path", "stone-path" }) },
    -- (with color-coding)
    {
        key = "railbow",
        name = "RailBow",
        tiles = {
            [-10] = "refined-concrete-red", [-9] = "refined-concrete-red",
            [-8] = "refined-concrete-orange", [-7] = "refined-concrete-orange",
            [-6] = "refined-concrete-yellow", [-5] = "refined-concrete-yellow",
            [-4] = "refined-concrete-acid", [-3] = "refined-concrete-acid",
            [-2] = "refined-concrete-green", [-1] = "refined-concrete-green",
            [1] = "refined-concrete-cyan", [2] = "refined-concrete-cyan",
            [3] = "refined-concrete-blue", [4] = "refined-concrete-blue",
            [5] = "refined-concrete-purple", [6] = "refined-concrete-purple",
            [7] = "refined-concrete-pink", [8] = "refined-concrete-pink",
            [9] = "refined-concrete-white", [10] = "refined-concrete-white",
        },
    },
    { key = "rainbow-concrete", name = "Rainbow concrete", tiles = rainbow("concrete-%s") },
    { key = "rainbow-stone-path", name = "Rainbow stone path", tiles = rainbow("stone-path-%s") },
}
