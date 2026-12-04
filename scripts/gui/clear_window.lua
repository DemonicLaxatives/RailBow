--- The clear filters window (the configuration window's tree button): what the
--- selected preset clears when its "Clear trees, rocks and cliffs" is on
--- (RailBowClear, presets.clears). Each kind (a checkbox) with every entity of
--- it in the game, as toggle buttons: on a blacklist, the ones pressed are
--- spared; on a whitelist, only they are cleared. Shows the selected preset
--- (again, when another is selected); closes with the configuration window.
---
--- Element names: clear_list; clear_trees, clear_rocks, clear_cliffs, each with
--- clear_entity_<name> buttons; railbow_clear_window_close.
local common = require("scripts.gui.common")
local presets = require("scripts.presets")

local lib = {}

lib.NAME = common.FILTERS
--- Buttons per row, and the list's height before it scrolls.
lib.COLUMNS = 10
lib.MAX_HEIGHT = 400

--- @param player LuaPlayer
--- @return LuaGuiElement|nil
function lib.get(player)
    return player.gui.screen[lib.NAME]
end

--- Every entity of a kind in the game, by order (a per-session cache:
--- prototypes don't change while the game runs). Rocks: the simple entities the
--- deconstruction planner's rock filter counts.
--- @type table<string, string[]>
local candidates = {}
--- @param kind string
--- @return string[]
local function entities_of(kind)
    if candidates[kind] then return candidates[kind] end
    local type = ({ trees = "tree", rocks = "simple-entity", cliffs = "cliff" })[kind]
    local list = {}
    for name, p in pairs(prototypes.get_entity_filtered { { filter = "type", type = type } }) do
        if not p.hidden and (kind ~= "rocks" or p.count_as_rock_for_filtered_deconstruction) then
            list[#list + 1] = p
        end
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.name < b.name
    end)
    for i, p in ipairs(list) do list[i] = p.name end
    candidates[kind] = list
    return list
end

--- @param content LuaGuiElement
--- @param player LuaPlayer
local function fill(content, player)
    content.clear()
    local preset = presets.selected(storage.railbow_tools[player.index])
    local clear = preset and preset.clear or presets.default_clear()
    local items, selected = {}, 1
    for i, l in ipairs(presets.CLEAR_LISTS) do
        items[i] = { "railbow-clear-list." .. l }
        if l == clear.list then selected = i end
    end
    -- (the list's kind as the pane's subheader, each kind's entities sunken below it)
    local bar = content.add { type = "frame", direction = "horizontal", style = "subheader_frame" }
    bar.style.horizontally_stretchable = true
    bar.style.left_padding = 8
    bar.add {
        type = "drop-down",
        name = "clear_list",
        items = items,
        selected_index = selected,
        tooltip = { "tooltips.railbow-clear-list" },
        tags = { group = "preset", action = "set_clear_list" },
    }
    local listed = {}
    for _, name in ipairs(clear.entities) do listed[name] = true end
    local pane = content.add { type = "scroll-pane", name = "clear_pane", horizontal_scroll_policy = "never", vertical_scroll_policy = "auto" }
    pane.style.maximal_height = lib.MAX_HEIGHT
    pane.style.padding = 12
    for _, kind in ipairs(presets.CLEAR_KINDS) do
        pane.add {
            type = "checkbox",
            name = "clear_" .. kind,
            caption = { "captions.railbow-clear-" .. kind },
            state = clear[kind],
            tooltip = { "tooltips.railbow-clear-" .. kind },
            tags = { group = "preset", action = "set_clear_kind", kind = kind },
        }
        local sunken = pane.add { type = "frame", style = "slot_button_deep_frame" }
        sunken.style.bottom_margin = 8
        local grid = sunken.add { type = "table", column_count = lib.COLUMNS, style = "filter_slot_table" }
        for _, name in ipairs(entities_of(kind)) do
            grid.add {
                type = "sprite-button",
                name = "clear_entity_" .. name,
                sprite = "entity/" .. name,
                style = "slot_button",
                toggled = listed[name] == true,
                enabled = clear[kind],
                tooltip = { "", prototypes.entity[name].localised_name, "\n", { "tooltips.railbow-clear-entity" } },
                tags = { group = "preset", action = "toggle_clear_entity", entity = name },
            }
        end
    end
end

--- Shows the selected preset's filters again.
--- @param player LuaPlayer
function lib.refresh(player)
    local frame = lib.get(player)
    local content = frame and common.find_in(frame, "clear_content")
    if content then fill(content, player) end
end

--- @param player LuaPlayer
function lib.open(player)
    if lib.get(player) then return end
    local frame = player.gui.screen.add { type = "frame", name = lib.NAME, direction = "vertical" }
    common.title_bar(frame, { "titles.railbow-clear-filters" }, "railbow_clear_window_close")
    local content = frame.add { type = "frame", name = "clear_content", direction = "vertical", style = "inside_shallow_frame" }
    fill(content, player)
    common.place_beside_main(player, frame, 1)
end

--- @param player LuaPlayer
function lib.close(player)
    local frame = lib.get(player)
    if frame then frame.destroy() end
end

return lib
