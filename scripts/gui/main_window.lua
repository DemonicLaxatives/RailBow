--- The configuration window (opened by the RailBow button): the preset bar, the
--- selected preset's tile pickers, and the status line.
---
--- Preset bar: a drop-down of the presets (the selected one is what the selection
--- tool lays, and what the pickers show), then new, rename, copy, delete, export,
--- import and the preset manager. Renaming swaps the drop-down for a text field
--- (window tag `renaming`).
---
--- Element names: preset_dropdown (or preset_name while renaming), preset_new,
--- preset_rename, preset_copy, preset_delete, preset_export, preset_import,
--- preset_manager_button; tile_table with tile_selector_<offset> (-10..10, not 0)
--- and tile_arrow; preset_mode (where sides meet: pattern.MODES); in clear_box,
--- clear_on, clear_filters_button, decoratives_on and decorative_filters_button;
--- status_label, status_bar; settings_button,
--- railbow_window_close.
local common = require("scripts.gui.common")
local pattern = require("scripts.pattern")
local presets = require("scripts.presets")
local status = require("scripts.gui.status")

local lib = {}

lib.NAME = common.MAIN

--- @param player LuaPlayer
--- @return LuaGuiElement|nil
function lib.get(player)
    return player.gui.screen[lib.NAME]
end

--- @param player LuaPlayer
--- @return RailBowSelectionTool
local function tool_of(player)
    return storage.railbow_tools[player.index]
end

--- @param bar LuaGuiElement
--- @param player LuaPlayer
--- @param renaming boolean
local function fill_bar(bar, player, renaming)
    bar.clear()
    local tool = tool_of(player)
    local selected = tool.selected_preset
    if renaming then
        local field = bar.add {
            type = "textfield",
            name = "preset_name",
            text = tool.presets[selected].name,
            tooltip = { "tooltips.railbow-preset-name" },
            tags = { group = "preset", action = "rename", index = selected },
        }
        field.style.horizontally_stretchable = true
        field.style.minimal_width = 0
        field.focus()
        field.select_all()
    else
        -- (the shown presets only: presets.visible)
        local names, shown = {}, 1
        for k, i in ipairs(presets.visible(tool)) do
            names[k] = tool.presets[i].name
            if i == selected then shown = k end
        end
        local dropdown = bar.add {
            type = "drop-down",
            name = "preset_dropdown",
            items = names,
            selected_index = shown,
            tooltip = { "tooltips.railbow-preset-dropdown" },
            tags = { group = "preset", action = "switch" },
        }
        dropdown.style.horizontally_stretchable = true
        dropdown.style.minimal_width = 0
    end

    local screen = player.gui.screen
    local strings = screen[common.STRINGS]
    local strings_mode = strings and strings.tags.mode
    local last = #tool.presets <= 1
    common.tool_button(bar, { name = "preset_new", sprite = "utility/add", tooltip = { "tooltips.railbow-add-preset" },
        tags = { group = "preset", action = "new" } })
    common.tool_button(bar, { name = "preset_rename", sprite = "utility/rename_icon", tooltip = { "tooltips.railbow-rename-preset" },
        auto_toggle = true, toggled = renaming, tags = { group = "preset", action = "toggle_rename", where = "bar" } })
    common.tool_button(bar, { name = "preset_copy", sprite = "utility/copy", tooltip = { "tooltips.railbow-copy-preset" },
        tags = { group = "preset", action = "copy" } })
    common.tool_button(bar, { name = "preset_delete", sprite = "utility/trash", style = "tool_button_red",
        tooltip = { last and "tooltips.railbow-delete-last-preset" or "tooltips.railbow-delete-preset" },
        enabled = not last, tags = { group = "preset", action = "delete" } })
    common.tool_button(bar, { name = "preset_export", sprite = "utility/export", tooltip = { "tooltips.railbow-export-preset" },
        auto_toggle = true, toggled = strings_mode == "export", tags = { group = "preset", action = "toggle_strings", mode = "export" } })
    common.tool_button(bar, { name = "preset_import", sprite = "utility/import", tooltip = { "tooltips.railbow-import-preset" },
        auto_toggle = true, toggled = strings_mode == "import", tags = { group = "preset", action = "toggle_strings", mode = "import" } })
    common.tool_button(bar, { name = "preset_manager_button", sprite = "utility/list_view", tooltip = { "tooltips.railbow-preset-manager" },
        auto_toggle = true, toggled = screen[common.MANAGER] ~= nil, tags = { group = "preset", action = "toggle_manager" } })
end

--- The pickers: one per offset, the arrow (the rail) in the middle; below
--- them, each one's distance from the rail.
--- @param grid LuaGuiElement
--- @param player LuaPlayer
local function fill_tiles(grid, player)
    grid.clear()
    local preset = presets.selected(tool_of(player))
    local tiles = preset and preset.tiles or {}
    for d = presets.MIN_OFFSET, presets.MAX_OFFSET do
        if d == 0 then
            grid.add {
                type = "sprite-button",
                name = "tile_arrow",
                sprite = "utility/indication_arrow",
                style = "slot_button",
                tooltip = { "", { "tooltips.railbow-gui-arrow" }, "\n", { "tooltips.railbow-swap-sides" } },
                tags = { group = "preset", action = "swap_sides" },
            }
        else
            grid.add {
                type = "choose-elem-button",
                name = "tile_selector_" .. d,
                elem_type = "tile",
                tile = common.shown_tile(tiles[d]),
                elem_filters = { { filter = "blueprintable" } },
                tooltip = { "tooltips.railbow-tile-picker", math.abs(d) },
                tags = { group = "tile", action = "set", click = "click", offset = d },
            }
        end
    end
    for d = presets.MIN_OFFSET, presets.MAX_OFFSET do
        local label = grid.add { type = "label", caption = d ~= 0 and tostring(math.abs(d)) or "", style = "count_label" }
        label.style.width = 40
        label.style.horizontal_align = "center"
    end
end

--- The mode drop-down shows the selected preset's.
--- @param dropdown LuaGuiElement
--- @param player LuaPlayer
local function show_mode(dropdown, player)
    local preset = presets.selected(tool_of(player))
    local mode = pattern.valid_mode(preset and preset.mode)
    for i, m in ipairs(pattern.MODES) do
        if m == mode then dropdown.selected_index = i end
    end
end

--- Whether the selected preset clears trees, rocks and cliffs, and decoratives,
--- each with the button for its filters (scripts/gui/clear_window.lua,
--- scripts/gui/decoratives_window.lua).
--- @param box LuaGuiElement
--- @param player LuaPlayer
local function fill_clear(box, player)
    box.clear()
    local preset = presets.selected(tool_of(player))
    local clear = preset and preset.clear or presets.default_clear()
    box.add {
        type = "checkbox",
        name = "clear_on",
        caption = { "captions.railbow-clear" },
        state = clear.on,
        tooltip = { "tooltips.railbow-clear" },
        tags = { group = "preset", action = "set_clear_on" },
    }
    common.tool_button(box, { name = "clear_filters_button", sprite = "entity/tree-01", tooltip = { "tooltips.railbow-clear-filters" },
        auto_toggle = true, toggled = player.gui.screen[common.FILTERS] ~= nil, tags = { group = "preset", action = "toggle_clear_filters" } })
    local decoratives = preset and preset.decoratives or presets.default_decoratives()
    box.add {
        type = "checkbox",
        name = "decoratives_on",
        caption = { "captions.railbow-clear-decoratives" },
        state = decoratives.on,
        tooltip = { "tooltips.railbow-clear-decoratives" },
        tags = { group = "preset", action = "set_decoratives_on" },
    }
    common.tool_button(box, { name = "decorative_filters_button", sprite = "decorative/green-bush-mini",
        tooltip = { "tooltips.railbow-decorative-filters" }, auto_toggle = true, toggled = player.gui.screen[common.DECORATIVES] ~= nil,
        tags = { group = "preset", action = "toggle_decorative_filters" } })
end

--- The preset bar, the tile pickers and the mode again (after the presets changed).
--- @param player LuaPlayer
function lib.refresh(player)
    local frame = lib.get(player)
    if not frame then return end
    local bar = common.find_in(frame, "preset_bar")
    if bar then fill_bar(bar, player, frame.tags.renaming == true) end
    local grid = common.find_in(frame, "tile_table")
    if grid then fill_tiles(grid, player) end
    local dropdown = common.find_in(frame, "preset_mode")
    if dropdown then show_mode(dropdown, player) end
    local box = common.find_in(frame, "clear_box")
    if box then fill_clear(box, player) end
end

--- Just the tile pickers again (also closes a picker's popup).
--- @param player LuaPlayer
function lib.refresh_tiles(player)
    local frame = lib.get(player)
    local grid = frame and common.find_in(frame, "tile_table")
    if grid then fill_tiles(grid, player) end
end

--- Renaming the selected preset in the bar, or not.
--- @param player LuaPlayer
--- @param on boolean
function lib.set_renaming(player, on)
    local frame = lib.get(player)
    if not frame then return end
    local tags = frame.tags
    tags.renaming = on or nil --[[@as boolean]]
    frame.tags = tags
    local bar = common.find_in(frame, "preset_bar")
    if bar then fill_bar(bar, player, on) end
end

--- @param player LuaPlayer
--- @param location GuiLocation|nil
function lib.open(player, location)
    if lib.get(player) then return end
    local frame = player.gui.screen.add { type = "frame", name = lib.NAME, direction = "vertical" }
    frame.location = location or { 75, 75 }
    common.title_bar(frame, { "titles.railbow-gui-title" }, "railbow_window_close")
    -- (the gear, before the close button; settings_window keeps it pressed while open)
    frame.title_bar.add {
        type = "sprite-button",
        name = "settings_button",
        index = #frame.title_bar.children,
        style = "frame_action_button",
        sprite = "railbow-settings-white",
        hovered_sprite = "railbow-settings-black",
        clicked_sprite = "railbow-settings-black",
        tooltip = { "tooltips.railbow-settings" },
        auto_toggle = true,
        mouse_button_filter = { "left" },
        tags = { group = "settings", action = "toggle" },
    }

    -- Sections: the preset bar as the pane's subheader, the pickers sunken in
    -- it, and one row of options and the status below them.
    local inside = frame.add { type = "frame", direction = "vertical", style = "inside_shallow_frame" }
    local subheader = inside.add { type = "frame", direction = "horizontal", style = "subheader_frame" }
    subheader.style.horizontally_stretchable = true
    subheader.style.left_padding = 8
    subheader.style.right_padding = 8
    local bar = subheader.add { type = "flow", name = "preset_bar", direction = "horizontal" }
    bar.style.vertical_align = "center"
    bar.style.horizontal_spacing = 4
    local content = inside.add { type = "flow", name = "content", direction = "vertical" }
    content.style.padding = 12
    content.style.vertical_spacing = 8
    local sides = content.add { type = "flow", name = "side_labels", direction = "horizontal" }
    sides.add { type = "label", caption = { "captions.railbow-left-side" }, style = "caption_label" }
    sides.add { type = "empty-widget" }.style.horizontally_stretchable = true
    sides.add { type = "label", caption = { "captions.railbow-right-side" }, style = "caption_label" }
    local sunken = content.add { type = "frame", direction = "vertical", style = "deep_frame_in_shallow_frame" }
    sunken.style.padding = 4
    local grid = sunken.add { type = "table", name = "tile_table", column_count = presets.MAX_OFFSET - presets.MIN_OFFSET + 1 }
    grid.style.horizontal_spacing = 2
    grid.style.vertical_spacing = 0
    local options = content.add { type = "flow", name = "options_line", direction = "horizontal" }
    options.style.vertical_align = "center"
    options.style.horizontal_spacing = 8
    options.add { type = "label", caption = { "captions.railbow-mode" }, tooltip = { "tooltips.railbow-mode" } }
    local items = {}
    for i, m in ipairs(pattern.MODES) do items[i] = { "railbow-mode." .. m } end
    local dropdown = options.add {
        type = "drop-down",
        name = "preset_mode",
        items = items,
        tooltip = { "tooltips.railbow-mode" },
        tags = { group = "preset", action = "set_mode" },
    }
    show_mode(dropdown, player)
    options.add { type = "line", direction = "vertical" }.style.height = 28
    local clear_box = options.add { type = "flow", name = "clear_box", direction = "horizontal" }
    clear_box.style.vertical_align = "center"
    clear_box.style.horizontal_spacing = 8
    fill_clear(clear_box, player)
    options.add { type = "empty-widget" }.style.horizontally_stretchable = true
    status.add(options)

    fill_bar(bar, player, false)
    fill_tiles(grid, player)
    status.update(player)
    player.opened = frame
end

return lib
