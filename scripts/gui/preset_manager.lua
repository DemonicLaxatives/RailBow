--- The preset manager window (the preset bar's list button): every preset in a
--- list, to select (click its name), move up and down, rename, copy and delete,
--- and a new one. Renaming swaps the name for a text field (window tag
--- `renaming`: the preset's index). Closes with the configuration window.
---
--- Element names: preset_manager_table, per row i preset_manager_label_<i> (or
--- preset_manager_name_<i> while renaming), preset_manager_up_<i>, _down_<i>,
--- _rename_<i>, _copy_<i>, _delete_<i>; preset_manager_new;
--- railbow_preset_manager_close.
local common = require("scripts.gui.common")

local lib = {}

lib.NAME = common.MANAGER
--- The list's width, and its height before it scrolls.
lib.WIDTH = 360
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
    local grid = pane.add { type = "table", name = "preset_manager_table", column_count = 6 }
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
                tooltip = { selected and "tooltips.railbow-selected-preset" or "tooltips.railbow-select-preset" },
                tags = selected and {} or { group = "preset", action = "select", index = i },
            }
        end
        name.style.horizontally_stretchable = true
        name.style.minimal_width = 160
        name.style.maximal_width = 220

        row_button(grid, "preset_manager_up_" .. i, "utility/hint_arrow_up", { "tooltips.railbow-move-preset-up" },
            { group = "preset", action = "move", index = i, delta = -1 }, { enabled = i > 1 })
        row_button(grid, "preset_manager_down_" .. i, "utility/hint_arrow_down", { "tooltips.railbow-move-preset-down" },
            { group = "preset", action = "move", index = i, delta = 1 }, { enabled = i < #list })
        row_button(grid, "preset_manager_rename_" .. i, "utility/rename_icon", { "tooltips.railbow-rename-preset" },
            { group = "preset", action = "toggle_rename", index = i, where = "manager" },
            { auto_toggle = true, toggled = renaming == i })
        row_button(grid, "preset_manager_copy_" .. i, "utility/copy", { "tooltips.railbow-copy-preset" },
            { group = "preset", action = "copy", index = i })
        row_button(grid, "preset_manager_delete_" .. i, "utility/trash",
            { #list > 1 and "tooltips.railbow-delete-preset" or "tooltips.railbow-delete-last-preset" },
            { group = "preset", action = "delete", index = i }, { enabled = #list > 1, style = "tool_button_red" })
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
    local content = frame.add { type = "frame", direction = "vertical", style = "inside_shallow_frame_with_padding" }
    local pane = content.add {
        type = "scroll-pane",
        name = "preset_manager_list",
        horizontal_scroll_policy = "never",
        vertical_scroll_policy = "auto",
    }
    pane.style.width = lib.WIDTH
    pane.style.maximal_height = lib.MAX_HEIGHT
    local bottom = content.add { type = "flow", direction = "horizontal" }
    bottom.style.top_margin = 8
    common.tool_button(bottom, { name = "preset_manager_new", sprite = "utility/add", tooltip = { "tooltips.railbow-add-preset" },
        tags = { group = "preset", action = "new" } })

    -- (beside the configuration window, below its title bar)
    local main = player.gui.screen[common.MAIN]
    if main then
        frame.location = { x = main.location.x, y = main.location.y + 200 * player.display_scale }
    else
        frame.force_auto_center()
    end
    lib.refresh(player)
end

--- @param player LuaPlayer
function lib.close(player)
    local frame = lib.get(player)
    if frame then frame.destroy() end
end

return lib
