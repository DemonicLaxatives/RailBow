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
    }
})