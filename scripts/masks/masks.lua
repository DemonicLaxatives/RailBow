--- The tiles around each rail piece, by rail type, then direction, then offset
--- from the rail (-10..10 without 0): which tiles that offset covers. Generated
--- by python_scripts/RailBowMasks.ipynb. Keyed by type, not name, so every rail of
--- a type (elevated rails, other mods' rails) gets its type's mask.
--- No game access: the unit tests load this.

local curved_rail_a = require("scripts.masks.curved_rail_a")
local curved_rail_b = require("scripts.masks.curved_rail_b")
local straight_rail = require("scripts.masks.straight_rail")
local half_diagonal_rail = require("scripts.masks.half_diagonal_rail")
local rail_ramp = require("scripts.masks.rail_ramp")

--- @class TileInfo
--- @field pos {x: integer, y: integer}  # the tile, from the rail's built position
--- @field n {x: number, v: number}      # (the normal there; unused)
--- @field o boolean                     # overlap: the tile counts half

--- @alias Mask table<integer, TileInfo[]>  # by offset

--- @type table<string, table<integer, Mask>>  # by rail type, then direction
local masks = {
    ["curved-rail-a"] = curved_rail_a,
    ["curved-rail-b"] = curved_rail_b,
    ["straight-rail"] = straight_rail,
    ["half-diagonal-rail"] = half_diagonal_rail,
    ["elevated-curved-rail-a"] = curved_rail_a,
    ["elevated-curved-rail-b"] = curved_rail_b,
    ["elevated-straight-rail"] = straight_rail,
    ["elevated-half-diagonal-rail"] = half_diagonal_rail,
    ["rail-ramp"] = rail_ramp,
}

return masks
