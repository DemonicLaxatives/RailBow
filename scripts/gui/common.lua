--- Pieces RailBow's windows share: their names, finding elements in them, the
--- title bar and the small icon buttons.
---
--- Every element that does something carries tags {group = ..., action = ...}
--- (and what the action needs, such as index or offset); scripts/gui/events.lua
--- routes the GUI events to scripts/gui/actions.lua by them. Element names are
--- unique across the windows, so code and tests find them by name.
local common = {}

common.MAIN = "railbow_window"
common.MANAGER = "railbow_preset_manager"
common.STRINGS = "railbow_string_window"
common.SETTINGS = "railbow_settings_window"
common.FILTERS = "railbow_clear_window"
common.DECORATIVES = "railbow_decoratives_window"
--- The windows, searched in this order. (Up to 1.2.x the export and import
--- windows had names of their own: on_configuration_changed closes those too.)
common.WINDOWS = { common.MAIN, common.MANAGER, common.STRINGS, common.SETTINGS, common.FILTERS, common.DECORATIVES }
common.OLD_WINDOWS = { "export_string_window", "import_string_window" }

--- @param element LuaGuiElement
--- @param name string
--- @return LuaGuiElement|nil
local function find_in(element, name)
    for _, child in pairs(element.children) do
        if child.name == name then return child end
        local found = find_in(child, name)
        if found then return found end
    end
    return nil
end
common.find_in = find_in

--- An element of RailBow's windows by name.
--- @param player LuaPlayer
--- @param name string
--- @return LuaGuiElement|nil
function common.find(player, name)
    for _, window_name in ipairs(common.WINDOWS) do
        local window = player.gui.screen[window_name]
        if window then
            if window.name == name then return window end
            local found = find_in(window, name)
            if found then return found end
        end
    end
    return nil
end

--- Whether RailBow can lay this tile: an item places it, as for the tiles the
--- pickers offer, so it can be a ghost and be mined again. A tile from a mod
--- since removed isn't, nor one only the map editor places (the base game's
--- coloured refined concrete).
--- @param name string
--- @return boolean
function common.placeable_tile(name)
    local tile = prototypes.tile[name]
    return tile ~= nil and next(tile.items_to_place_this or {}) ~= nil
end

--- A tile's name if RailBow can lay it (common.placeable_tile), so a picker can
--- show it; others show empty.
--- @param name string|nil
--- @return string|nil
function common.shown_tile(name)
    return name and common.placeable_tile(name) and name or nil
end

--- Where the preset manager (column 0) and the export / import window (column 1)
--- open: side by side, below the configuration window. Centred without it.
--- @param player LuaPlayer
--- @param frame LuaGuiElement
--- @param column integer
function common.place_below_main(player, frame, column)
    local main = player.gui.screen[common.MAIN]
    if not main then
        frame.force_auto_center()
        return
    end
    local scale = player.display_scale
    frame.location = {
        x = main.location.x + column * common.BELOW_MAIN_COLUMN * scale,
        y = main.location.y + common.BELOW_MAIN_OFFSET * scale,
    }
end
--- Where the settings window (row 0) and the clear or decorative filters window
--- (row 1, one at a time) open:
--- to the right of the configuration window, one above the other. Centred
--- without it.
--- @param player LuaPlayer
--- @param frame LuaGuiElement
--- @param row integer
function common.place_beside_main(player, frame, row)
    local main = player.gui.screen[common.MAIN]
    if not main then
        frame.force_auto_center()
        return
    end
    local scale = player.display_scale
    frame.location = {
        x = main.location.x + common.MAIN_WIDTH * scale,
        y = main.location.y + row * common.BESIDE_MAIN_ROW * scale,
    }
end
--- The configuration window's height and width (about), the preset manager's
--- and the export window's width and a gap, and the settings window's height
--- and a gap, at display scale 1.
common.BELOW_MAIN_OFFSET = 250
common.BELOW_MAIN_COLUMN = 460
common.MAIN_WIDTH = 930
common.BESIDE_MAIN_ROW = 215

--- A window's title bar: the title, a handle to drag the window by, and a close
--- button (named `close_name`).
--- @param frame LuaGuiElement
--- @param caption LocalisedString
--- @param close_name string
function common.title_bar(frame, caption, close_name)
    local bar = frame.add { type = "flow", name = "title_bar", direction = "horizontal" }
    bar.drag_target = frame
    bar.style.horizontal_spacing = 8
    bar.add { type = "label", style = "frame_title", caption = caption, ignored_by_interaction = true }
    local dragger = bar.add { type = "empty-widget", style = "draggable_space_header", ignored_by_interaction = true }
    dragger.style.horizontally_stretchable = true
    dragger.style.height = 24
    dragger.style.minimal_width = 24
    bar.add {
        type = "sprite-button",
        name = close_name,
        style = "frame_action_button",
        sprite = "utility/close",
        mouse_button_filter = { "left" },
        tags = { group = "window", action = "close", window = frame.name },
    }
end

--- A small icon button.
--- @param parent LuaGuiElement
--- @param params table  # LuaGuiElement.add's, without type; style defaults to tool_button
--- @return LuaGuiElement
function common.tool_button(parent, params)
    params.type = "sprite-button"
    params.style = params.style or "tool_button"
    params.mouse_button_filter = params.mouse_button_filter or { "left" }
    return parent.add(params)
end

return common
