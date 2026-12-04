--- The preset manager window (the preset bar's list button): every preset in a
--- list, to select (click its name), move up and down, hide from the drop-down
--- (the eye: presets.set_hidden), rename, copy and delete, and a new one. Renaming swaps the name for a text field (window tag
--- `renaming`: the preset's index). Closes with the configuration window.
---
--- Element names: preset_manager_table, per row i preset_manager_label_<i> (or
--- preset_manager_name_<i> while renaming), preset_manager_up_<i>, _down_<i>,
--- _visible_<i>, _rename_<i>, _copy_<i>, _delete_<i>; preset_manager_new,
--- preset_manager_export_book;
--- railbow_preset_manager_close.
local common = require("scripts.gui.common")
local presets = require("scripts.presets")

local lib = {}

lib.NAME = common.MANAGER
--- The list's width, and its height before it scrolls.
lib.WIDTH = 420
lib.MAX_HEIGHT = 400

--- @param player LuaPlayer
--- @return LuaGuiElement|nil
function lib.get(player)
    return player.gui.screen[lib.NAME]
end

--- @param parent LuaGuiElement
--- @param name string
--- @param sprite string
--- @param tooltip LocalisedString
--- @param tags table
--- @param extra table|nil
local function row_button(parent, name, sprite, tooltip, tags, extra)
    local params = { name = name, sprite = sprite, tooltip = tooltip, tags = tags }
    for k, v in pairs(extra or {}) do params[k] = v end
    local button = common.tool_button(parent, params)
    button.style.size = 24
    button.style.padding = 0
    return button
end

--- @param pane LuaGuiElement
--- @param player LuaPlayer
--- @param renaming integer|nil
local function fill_list(pane, player, renaming)
    pane.clear()
    local tool = storage.railbow_tools[player.index]
    local list = tool.presets
    local grid = pane.add { type = "table", name = "preset_manager_table", column_count = 7, style = "railbow_striped_table" }
    grid.style.vertical_align = "center"
    grid.style.horizontally_stretchable = true
    for i, preset in ipairs(list) do
        local selected = i == tool.selected_preset
        local name
        if renaming == i then
            name = grid.add {
                type = "textfield",
                name = "preset_manager_name_" .. i,
                text = preset.name,
                tooltip = { "tooltips.railbow-preset-name" },
                tags = { group = "preset", action = "rename", index = i, where = "manager" },
            }
            name.focus()
            name.select_all()
        else
            name = grid.add {
                type = "label",
                name = "preset_manager_label_" .. i,
                caption = preset.name,
                style = selected and "caption_label" or "label",
                tooltip = { selected and "tooltips.railbow-selected-preset"
                    or preset.hidden and "tooltips.railbow-hidden-preset" or "tooltips.railbow-select-preset" },
                -- (a label with an action is clickable: the shown ones but the selected)
                tags = (selected or preset.hidden) and {} or { group = "preset", action = "select", index = i },
            }
            if preset.hidden then name.style.font_color = { 0.55, 0.55, 0.55 } end
        end
        name.style.horizontally_stretchable = true
        name.style.minimal_width = 160
        name.style.maximal_width = 220

        row_button(grid, "preset_manager_up_" .. i, "utility/hint_arrow_up", { "tooltips.railbow-move-preset-up" },
            { group = "preset", action = "move", index = i, delta = -1 }, { enabled = i > 1 })
        row_button(grid, "preset_manager_down_" .. i, "utility/hint_arrow_down", { "tooltips.railbow-move-preset-down" },
            { group = "preset", action = "move", index = i, delta = 1 }, { enabled = i < #list })
        local can_toggle = preset.hidden or presets.can_hide(tool, i)
        row_button(grid, "preset_manager_visible_" .. i, "railbow-eye",
            { preset.hidden and "tooltips.railbow-show-preset" or can_toggle and "tooltips.railbow-hide-preset" or "tooltips.railbow-hide-last-preset" },
            { group = "preset", action = "toggle_hidden", index = i },
            { auto_toggle = true, toggled = not preset.hidden, enabled = can_toggle == true })
        row_button(grid, "preset_manager_rename_" .. i, "utility/rename_icon", { "tooltips.railbow-rename-preset" },
            { group = "preset", action = "toggle_rename", index = i, where = "manager" },
            { auto_toggle = true, toggled = renaming == i })
        row_button(grid, "preset_manager_copy_" .. i, "utility/copy", { "tooltips.railbow-copy-preset" },
            { group = "preset", action = "copy", index = i })
        row_button(grid, "preset_manager_delete_" .. i, "utility/trash",
            { #list > 1 and "tooltips.railbow-delete-preset" or "tooltips.railbow-delete-last-preset" },
            { group = "preset", action = "delete", index = i }, { enabled = #list > 1 })
    end
end

--- The list again (nothing when closed).
--- @param player LuaPlayer
function lib.refresh(player)
    local frame = lib.get(player)
    if not frame then return end
    local pane = common.find_in(frame, "preset_manager_list")
    if pane then fill_list(pane, player, frame.tags.renaming --[[@as integer|nil]]) end
end

--- Renaming preset `index` in the list (nil: none).
--- @param player LuaPlayer
--- @param index integer|nil
function lib.set_renaming(player, index)
    local frame = lib.get(player)
    if not frame then return end
    local tags = frame.tags
    tags.renaming = index --[[@as integer]]
    frame.tags = tags
    lib.refresh(player)
end

--- @param player LuaPlayer
function lib.open(player)
    if lib.get(player) then return end
    local frame = player.gui.screen.add { type = "frame", name = lib.NAME, direction = "vertical" }
    common.title_bar(frame, { "titles.railbow-preset-manager" }, "railbow_preset_manager_close")
    -- (as the configuration window: the buttons as the pane's subheader, the list sunken in it)
    local content = frame.add { type = "frame", direction = "vertical", style = "inside_shallow_frame" }
    local subheader = content.add { type = "frame", direction = "horizontal", style = "subheader_frame" }
    subheader.style.horizontally_stretchable = true
    subheader.style.left_padding = 8
    local bottom = subheader.add { type = "flow", direction = "horizontal" }
    bottom.style.horizontal_spacing = 4
    local body = content.add { type = "frame", direction = "vertical", style = "deep_frame_in_shallow_frame" }
    body.style.margin = 12
    local pane = body.add {
        type = "scroll-pane",
        name = "preset_manager_list",
        horizontal_scroll_policy = "never",
        vertical_scroll_policy = "auto",
    }
    pane.style.width = lib.WIDTH
    pane.style.maximal_height = lib.MAX_HEIGHT
    common.tool_button(bottom, { name = "preset_manager_new", sprite = "utility/add", tooltip = { "tooltips.railbow-add-preset" },
        tags = { group = "preset", action = "new" } })
    common.tool_button(bottom, { name = "preset_manager_export_book", sprite = "item/blueprint-book",
        tooltip = { "tooltips.railbow-export-book" }, tags = { group = "preset", action = "export_book" } })

    common.place_below_main(player, frame, 0)
    lib.refresh(player)
end

--- @param player LuaPlayer
function lib.close(player)
    local frame = lib.get(player)
    if frame then frame.destroy() end
end

return lib
