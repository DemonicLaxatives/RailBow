--- The decorative filters window (the configuration window's bush button): which
--- decoratives the selected preset clears when its "Clear decoratives" is on
--- (RailBowClearDecoratives, presets.clears_decorative). A section per planet
--- whose map generation places decoratives, from the prototypes (so a mod's
--- planet gets one too), with its decoratives as toggle buttons: on a
--- blacklist, the ones pressed are spared; on a whitelist, only they are
--- cleared. A decorative several planets place is in each of their sections;
--- those no planet places are under "Other". Shows the selected preset (again,
--- when another is selected); closes with the configuration window. It opens
--- where the clear filters window does: one of the two at a time.
---
--- Element names: decoratives_list; decoratives_section_<section> labels, each
--- with decorative_<section>_<name> buttons (section: a planet's name, or
--- "other"); railbow_decoratives_window_close.
local common = require("scripts.gui.common")
local presets = require("scripts.presets")

local lib = {}

lib.NAME = common.DECORATIVES
--- Buttons per row, and the list's height before it scrolls.
lib.COLUMNS = 10
lib.MAX_HEIGHT = 400

--- @param player LuaPlayer
--- @return LuaGuiElement|nil
function lib.get(player)
    return player.gui.screen[lib.NAME]
end

--- @param list {name: string, order: string}[]
local function by_order(list)
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.name < b.name
    end)
end

--- The sections, in order: {key, caption, decoratives (names, by order)} (a
--- per-session cache: prototypes don't change while the game runs).
--- @type {key: string, caption: LocalisedString, decoratives: string[]}[]|nil
local sections
--- @return {key: string, caption: LocalisedString, decoratives: string[]}[]
local function sections_of()
    if sections then return sections end
    local planets = {}
    for _, location in pairs(prototypes.space_location) do
        local settings = location.map_gen_settings
        local placed = settings and settings.autoplace_settings and settings.autoplace_settings.decorative
        if placed and placed.settings and next(placed.settings) then planets[#planets + 1] = location end
    end
    by_order(planets)
    local decoratives = {}
    for _, d in pairs(prototypes.decorative) do
        if not d.hidden then decoratives[#decoratives + 1] = d end
    end
    by_order(decoratives)
    sections = {}
    local placed_somewhere = {}
    for _, planet in ipairs(planets) do
        local placed = planet.map_gen_settings.autoplace_settings.decorative.settings
        local names = {}
        for _, d in ipairs(decoratives) do
            if placed[d.name] then
                names[#names + 1] = d.name
                placed_somewhere[d.name] = true
            end
        end
        if #names > 0 then
            sections[#sections + 1] = { key = planet.name, caption = { "", "[img=space-location/" .. planet.name .. "] ", planet.localised_name }, decoratives = names }
        end
    end
    local others = {}
    for _, d in ipairs(decoratives) do
        if not placed_somewhere[d.name] then others[#others + 1] = d.name end
    end
    if #others > 0 then sections[#sections + 1] = { key = "other", caption = { "captions.railbow-decoratives-other" }, decoratives = others } end
    return sections
end

--- @param content LuaGuiElement
--- @param player LuaPlayer
local function fill(content, player)
    content.clear()
    local preset = presets.selected(storage.railbow_tools[player.index])
    local setting = preset and preset.decoratives or presets.default_decoratives()
    local items, selected = {}, 1
    for i, l in ipairs(presets.CLEAR_LISTS) do
        items[i] = { "railbow-clear-list." .. l }
        if l == setting.list then selected = i end
    end
    local bar = content.add { type = "frame", direction = "horizontal", style = "subheader_frame" }
    bar.style.horizontally_stretchable = true
    bar.style.left_padding = 8
    bar.add {
        type = "drop-down",
        name = "decoratives_list",
        items = items,
        selected_index = selected,
        tooltip = { "tooltips.railbow-decoratives-list" },
        tags = { group = "preset", action = "set_decoratives_list" },
    }
    local listed = {}
    for _, name in ipairs(setting.decoratives) do listed[name] = true end
    local pane = content.add { type = "scroll-pane", name = "decoratives_pane", horizontal_scroll_policy = "never", vertical_scroll_policy = "auto" }
    pane.style.maximal_height = lib.MAX_HEIGHT
    pane.style.padding = 12
    for _, section in ipairs(sections_of()) do
        pane.add { type = "label", name = "decoratives_section_" .. section.key, caption = section.caption, style = "caption_label" }
        local sunken = pane.add { type = "frame", style = "slot_button_deep_frame" }
        sunken.style.bottom_margin = 8
        local grid = sunken.add { type = "table", column_count = lib.COLUMNS, style = "filter_slot_table" }
        for _, name in ipairs(section.decoratives) do
            grid.add {
                type = "sprite-button",
                name = "decorative_" .. section.key .. "_" .. name,
                sprite = "decorative/" .. name,
                style = "slot_button",
                toggled = listed[name] == true,
                tooltip = { "", prototypes.decorative[name].localised_name, "\n", { "tooltips.railbow-clear-decorative" } },
                tags = { group = "preset", action = "toggle_clear_decorative", decorative = name },
            }
        end
    end
end

--- Shows the selected preset's filters again.
--- @param player LuaPlayer
function lib.refresh(player)
    local frame = lib.get(player)
    local content = frame and common.find_in(frame, "decoratives_content")
    if content then fill(content, player) end
end

--- Presses or releases a decorative's buttons (one in each section it's in).
--- @param player LuaPlayer
--- @param name string
--- @param toggled boolean
function lib.show_toggled(player, name, toggled)
    local frame = lib.get(player)
    if not frame then return end
    for _, section in ipairs(sections_of()) do
        local button = common.find_in(frame, "decorative_" .. section.key .. "_" .. name)
        if button then button.toggled = toggled end
    end
end

--- @param player LuaPlayer
function lib.open(player)
    if lib.get(player) then return end
    local frame = player.gui.screen.add { type = "frame", name = lib.NAME, direction = "vertical" }
    common.title_bar(frame, { "titles.railbow-decorative-filters" }, "railbow_decoratives_window_close")
    local content = frame.add { type = "frame", name = "decoratives_content", direction = "vertical", style = "inside_shallow_frame" }
    fill(content, player)
    common.place_beside_main(player, frame, 1)
end

--- @param player LuaPlayer
function lib.close(player)
    local frame = lib.get(player)
    if frame then frame.destroy() end
end

return lib
