-- GUI styles.
local styles = data.raw["gui-style"].default

-- Lists (the preset manager, the settings): a table whose odd rows are shaded,
-- as in the game's own lists (the same graphic). From Bézierio.
styles.railbow_striped_table = {
    type = "table_style",
    parent = "table",
    horizontal_spacing = 8,
    vertical_spacing = 0,
    top_cell_padding = 2,
    bottom_cell_padding = 2,
    left_cell_padding = 4,
    right_cell_padding = 4,
    odd_row_graphical_set = {
        filename = "__core__/graphics/gui-new.png",
        position = { 472, 25 },
        size = 1,
    },
}
