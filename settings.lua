data:extend({
    {
    type = "int-setting",
    name = "railbow-work-per-tick",
    setting_type = "runtime-global",
    -- (scripts/calculator.lua: a rail costs its mask's tiles, a tile 4)
    default_value = 4000,
    minimum_value = 100,
    maximum_value = 400000,
    order = "a",
    localised_name = {"settings-name.railbow-work-per-tick"},
    localised_description = {"settings-description.railbow-work-per-tick"}
    },
    {
        type = "string-setting",
        name = "railbow-cover-tiles",
        setting_type = "runtime-per-user",
        default_value = "",
        allow_blank = true,
        order = "d",
        localised_name = {"settings-name.railbow-cover-tiles"},
        localised_description = {"settings-description.railbow-cover-tiles"}
    },
    {
        type = "bool-setting",
        name = "railbow-instant-build",
        setting_type = "runtime-per-user",
        default_value = true,
        order = "c",
        localised_name = {"settings-name.railbow-instant-build"},
        localised_description = {"settings-description.railbow-instant-build"}
    }
})