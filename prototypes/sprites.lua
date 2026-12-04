-- The settings window's gear in the configuration window's title bar (white,
-- black when hovered or pressed), from Bézierio.
for _, colour in ipairs({ "white", "black" }) do
    data:extend {
        {
            type = "sprite",
            name = "railbow-settings-" .. colour,
            filename = "__RailBow__/graphics/settings-" .. colour .. ".png",
            size = 32,
            scale = 0.5,
            flags = { "gui-icon" },
        },
    }
end
