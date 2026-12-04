--- The settings window (the gear in the configuration window's title bar), a player's settings, kept with
--- their presets (storage.railbow_tools): the cover tiles a force selection lays
--- (scripts/cover.lua), in order, and, in a development checkout only
--- (scripts/debug.lua), instant build. Closes with the configuration window.
---
--- Element names: settings_cover_<k> (1..COVER_SLOTS), settings_instant_build;
--- railbow_settings_window_close.
local common = require("scripts.gui.common")

local lib = {}

lib.NAME = common.SETTINGS
--- How many cover tiles the player can put in order.
lib.COVER_SLOTS = 4
--- A development checkout (scripts/debug.lua is there; releases leave it out).
lib.DEBUG = pcall(require, "scripts.debug")

--- @param player LuaPlayer
--- @return LuaGuiElement|nil
function lib.get(player)
    return player.gui.screen[lib.NAME]
end

--- The player's cover items, in order (those a mod has since removed, or that
--- place no tile, left out).
--- @param tool RailBowSelectionTool
--- @return string[]
function lib.cover_items(tool)
    local out = {}
    for _, name in ipairs(tool.cover_tiles or {}) do
        local item = prototypes.item[name]
        if item and item.place_as_tile_result then out[#out + 1] = name end
    end
    return out
end

--- Instant build where the game lets the player build for free: always in a
--- release, the player's choice in a development checkout.
--- @param tool RailBowSelectionTool
--- @return boolean
function lib.instant_build(tool)
    return not lib.DEBUG or tool.instant_build ~= false
end

--- @param player LuaPlayer
function lib.open(player)
    if lib.get(player) then return end
    local tool = storage.railbow_tools[player.index]
    local frame = player.gui.screen.add { type = "frame", name = lib.NAME, direction = "vertical" }
    common.title_bar(frame, { "titles.railbow-settings" }, "railbow_settings_window_close")
    local inside = frame.add { type = "frame", direction = "vertical", style = "inside_shallow_frame_with_padding" }
    local content = inside.add { type = "flow", direction = "vertical" }
    content.style.vertical_spacing = 8
    local function section(name)
        local grid = content.add { type = "table", name = name, column_count = 2, style = "railbow_striped_table" }
        grid.style.vertical_align = "center"
        grid.style.horizontally_stretchable = true
        grid.style.column_alignments[2] = "right"
        return grid
    end
    local grid = section("settings_table")
    grid.add { type = "label", caption = { "settings-name.railbow-cover-tiles" }, tooltip = { "tooltips.railbow-cover-tiles" } }
    local slots = grid.add { type = "flow", direction = "horizontal" }
    slots.style.horizontal_spacing = 2
    local chosen = lib.cover_items(tool)
    for k = 1, lib.COVER_SLOTS do
        slots.add {
            type = "choose-elem-button",
            name = "settings_cover_" .. k,
            elem_type = "item",
            item = chosen[k],
            elem_filters = { { filter = "place-as-tile" } },
            tooltip = { "tooltips.railbow-cover-tiles" },
            tags = { group = "settings", action = "set_cover" },
        }
    end
    if lib.DEBUG then
        -- (marked, in a section of its own: releases don't have it)
        content.add { type = "line" }
        local note = content.add { type = "label", caption = { "captions.railbow-development" }, tooltip = { "tooltips.railbow-development" },
            style = "caption_label" }
        note.style.font_color = { 1, 0.6, 0.2 }
        grid = section("settings_development_table")
        grid.add { type = "label", caption = { "settings-name.railbow-instant-build" }, tooltip = { "settings-description.railbow-instant-build" } }
        grid.add {
            type = "checkbox",
            name = "settings_instant_build",
            state = tool.instant_build ~= false,
            tooltip = { "settings-description.railbow-instant-build" },
            tags = { group = "settings", action = "set_instant_build" },
        }
    end
    common.place_beside_main(player, frame, 0)
    local gear = common.find(player, "settings_button")
    if gear then gear.toggled = true end
end

--- @param player LuaPlayer
function lib.close(player)
    local frame = lib.get(player)
    if frame then frame.destroy() end
    local gear = common.find(player, "settings_button")
    if gear then gear.toggled = false end
end

--- The cover slots, read back: the items in order, empty slots closing up.
--- @param player LuaPlayer
--- @return string[]
function lib.read_cover(player)
    local list = {}
    local frame = lib.get(player)
    if not frame then return list end
    for k = 1, lib.COVER_SLOTS do
        local slot = common.find_in(frame, "settings_cover_" .. k)
        local name = slot and slot.elem_value --[[@as string|nil]]
        if name then list[#list + 1] = name end
    end
    return list
end

return lib
