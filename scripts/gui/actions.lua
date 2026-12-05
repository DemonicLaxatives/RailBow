--- What RailBow's GUI elements do, by their tags: actions[tags.group][action]
--- (scripts/gui/events.lua routes the events here). Each takes the player, the
--- element and the event.
---
--- Groups: window (open, close), preset (the preset bar, the preset manager and
--- the export / import window), tile (the tile pickers), settings (the settings
--- window).
local clear_window = require("scripts.gui.clear_window")
local common = require("scripts.gui.common")
local decoratives_window = require("scripts.gui.decoratives_window")
local main_window = require("scripts.gui.main_window")
local names = require("scripts.names")
local pattern = require("scripts.pattern")
local preset_blueprint = require("scripts.preset_blueprint")
local preset_manager = require("scripts.gui.preset_manager")
local presets = require("scripts.presets")
local refresh = require("scripts.gui.refresh")
local settings_window = require("scripts.gui.settings_window")
local string_window = require("scripts.gui.string_window")

local actions = {}

--- @param player LuaPlayer
--- @return RailBowSelectionTool
local function tool_of(player)
    return storage.railbow_tools[player.index]
end

--- @param player LuaPlayer
local function close_all(player)
    preset_manager.close(player)
    string_window.close(player)
    settings_window.close(player)
    clear_window.close(player)
    decoratives_window.close(player)
    local frame = main_window.get(player)
    if frame then frame.destroy() end
end
actions.close_all = close_all

--- @param player LuaPlayer
local function open(player)
    main_window.open(player)
end
actions.open = open

-- Windows ------------------------------------------------------------------

actions.window = {}

--- The RailBow button: open or close the configuration window.
function actions.window.toggle(player)
    if main_window.get(player) then close_all(player) else open(player) end
end

--- A window's close button: the configuration window takes the others with it.
function actions.window.close(player, element)
    local name = element.tags.window
    if name == common.MAIN then
        close_all(player)
    elseif name == common.MANAGER then
        preset_manager.close(player)
        main_window.refresh(player)
    elseif name == common.STRINGS then
        string_window.close(player)
        main_window.refresh(player)
    elseif name == common.SETTINGS then
        settings_window.close(player)
    elseif name == common.FILTERS then
        clear_window.close(player)
        main_window.refresh(player)
    elseif name == common.DECORATIVES then
        decoratives_window.close(player)
        main_window.refresh(player)
    end
end

-- Presets ------------------------------------------------------------------

actions.preset = {}

--- The preset index an element acts on: its own (the manager's rows), else the
--- selected preset (the preset bar).
--- @return integer
local function index_of(player, element)
    return element.tags.index --[[@as integer?]] or tool_of(player).selected_preset
end

--- The drop-down: select a preset.
function actions.preset.switch(player, element)
    local tool = tool_of(player)
    presets.select(tool, presets.visible(tool)[element.selected_index])
    refresh(player)
end

--- A name in the manager: select that preset.
function actions.preset.select(player, element)
    presets.select(tool_of(player), element.tags.index --[[@as integer]])
    refresh(player)
end

--- A new, empty preset, selected.
function actions.preset.new(player)
    local tool = tool_of(player)
    local index = presets.add(tool)
    presets.select(tool, index)
    names.translate(player, tool.presets[index], { "railbow-preset-name.numbered", index })
    refresh(player)
end

--- A copy of a preset, selected.
function actions.preset.copy(player, element)
    local tool = tool_of(player)
    local source = tool.presets[index_of(player, element)]
    local index = presets.copy(tool, index_of(player, element))
    if index then
        presets.select(tool, index)
        names.translate(player, tool.presets[index], { "railbow-preset-name.copy", source.name })
    end
    refresh(player)
end

--- Delete a preset (the button is off for the last one).
function actions.preset.delete(player, element)
    local index = index_of(player, element)
    if presets.delete(tool_of(player), index) then
        -- (a row being renamed may have moved: stop renaming)
        main_window.set_renaming(player, false)
        preset_manager.set_renaming(player, nil)
        refresh(player)
    end
end

--- The mode drop-down: where sides meet, for the selected preset.
function actions.preset.set_mode(player, element)
    local preset = presets.selected(tool_of(player))
    local mode = pattern.MODES[element.selected_index]
    if preset and mode then preset.mode = mode end
    -- (the export string carries the mode)
    string_window.refresh(player)
end

--- The arrow between the pickers: swap the selected preset's sides.
function actions.preset.swap_sides(player)
    local preset = presets.selected(tool_of(player))
    if not preset then return end
    presets.swap_sides(preset)
    main_window.refresh(player)
    string_window.refresh(player)
end

--- Changes what the selected preset clears, then shows it again.
--- @param player LuaPlayer
--- @param change fun(clear: RailBowClear)
--- @param keep_filters boolean|nil  # the filters window as it is (it shows the change already)
local function change_clear(player, change, keep_filters)
    local preset = presets.selected(tool_of(player))
    if not preset then return end
    local clear = preset.clear or presets.default_clear()
    change(clear)
    preset.clear = presets.valid_clear(clear)
    main_window.refresh(player)
    if not keep_filters then clear_window.refresh(player) end
    string_window.refresh(player)
end

--- The "Clear trees, rocks and cliffs" checkbox.
function actions.preset.set_clear_on(player, element)
    change_clear(player, function(clear) clear.on = element.state end)
end

--- The tree button beside it: open or close the clear filters window (it opens
--- where the decorative filters window is: that one closes).
function actions.preset.toggle_clear_filters(player)
    if clear_window.get(player) then
        clear_window.close(player)
    else
        decoratives_window.close(player)
        clear_window.open(player)
    end
    main_window.refresh(player)
end

--- A Clear trees / rocks / cliffs checkbox.
function actions.preset.set_clear_kind(player, element)
    change_clear(player, function(clear) clear[element.tags.kind --[[@as string]]] = element.state end)
end

--- The clear list's drop-down: whitelist or blacklist.
function actions.preset.set_clear_list(player, element)
    change_clear(player, function(clear) clear.list = presets.CLEAR_LISTS[element.selected_index] end)
end

--- An entity's button in the clear filters window: on the list, or off it.
function actions.preset.toggle_clear_entity(player, element)
    local name = element.tags.entity --[[@as string]]
    -- (not rebuilt: the list would scroll back to the top)
    change_clear(player, function(clear)
        local kept = {}
        for _, entity in ipairs(clear.entities) do
            if entity ~= name then kept[#kept + 1] = entity end
        end
        local added = #kept == #clear.entities
        if added then kept[#kept + 1] = name end
        clear.entities = kept
        element.toggled = added
    end, true)
end

--- Changes which decoratives the selected preset clears, then shows it again.
--- @param player LuaPlayer
--- @param change fun(decoratives: RailBowClearDecoratives)
--- @param keep_filters boolean|nil  # the filters window as it is (it shows the change already)
local function change_decoratives(player, change, keep_filters)
    local preset = presets.selected(tool_of(player))
    if not preset then return end
    local decoratives = preset.decoratives or presets.default_decoratives()
    change(decoratives)
    preset.decoratives = presets.valid_decoratives(decoratives)
    main_window.refresh(player)
    if not keep_filters then decoratives_window.refresh(player) end
    string_window.refresh(player)
end

--- The "Clear decoratives" checkbox.
function actions.preset.set_decoratives_on(player, element)
    change_decoratives(player, function(decoratives) decoratives.on = element.state end)
end

--- The bush button beside it: open or close the decorative filters window (it
--- opens where the clear filters window is: that one closes).
function actions.preset.toggle_decorative_filters(player)
    if decoratives_window.get(player) then
        decoratives_window.close(player)
    else
        clear_window.close(player)
        decoratives_window.open(player)
    end
    main_window.refresh(player)
end

--- The decorative filters' drop-down: whitelist or blacklist.
function actions.preset.set_decoratives_list(player, element)
    change_decoratives(player, function(decoratives) decoratives.list = presets.CLEAR_LISTS[element.selected_index] end)
end

--- A decorative's button in the decorative filters window: on the list, or off it.
function actions.preset.toggle_clear_decorative(player, element)
    local name = element.tags.decorative --[[@as string]]
    -- (not rebuilt: the list would scroll back to the top)
    change_decoratives(player, function(decoratives)
        local kept = {}
        for _, d in ipairs(decoratives.decoratives) do
            if d ~= name then kept[#kept + 1] = d end
        end
        local added = #kept == #decoratives.decoratives
        if added then kept[#kept + 1] = name end
        decoratives.decoratives = kept
        decoratives_window.show_toggled(player, name, added)
    end, true)
end

--- The manager's eye: hide a preset from the drop-down, or show it again.
function actions.preset.toggle_hidden(player, element)
    local tool = tool_of(player)
    local index = element.tags.index --[[@as integer]]
    local preset = tool.presets[index]
    presets.set_hidden(tool, index, not (preset and preset.hidden))
    refresh(player)
end

--- The manager's arrows: move a preset up or down.
function actions.preset.move(player, element)
    local tags = element.tags
    if presets.move(tool_of(player), tags.index --[[@as integer]], tags.delta --[[@as integer]]) then
        preset_manager.set_renaming(player, nil)
        refresh(player)
    end
end

--- The rename buttons: a text field in place of the name, or the name again.
function actions.preset.toggle_rename(player, element)
    if element.tags.where == "manager" then
        local frame = preset_manager.get(player)
        local index = element.tags.index --[[@as integer]]
        preset_manager.set_renaming(player, (frame and frame.tags.renaming ~= index) and index or nil)
    else
        local frame = main_window.get(player)
        main_window.set_renaming(player, not (frame and frame.tags.renaming))
    end
end

--- Enter in a name field: rename (a blank name keeps the old one).
function actions.preset.rename(player, element)
    presets.rename(tool_of(player), element.tags.index --[[@as integer]], element.text)
    if element.tags.where == "manager" then
        preset_manager.set_renaming(player, nil)
    else
        main_window.set_renaming(player, false)
    end
    refresh(player)
end

--- Export / import: open that window, or close it if it's showing already. Import
--- while holding a preset blueprint or book: its presets added at once.
function actions.preset.toggle_strings(player, element)
    local mode = element.tags.mode --[[@as RailBowStringMode]]
    if mode == "import" and preset_blueprint.holds_presets(player) then
        preset_blueprint.import(player)
        refresh(player)
        return
    end
    local frame = string_window.get(player)
    if frame and frame.tags.mode == mode then
        string_window.close(player)
    else
        string_window.open(player, mode)
    end
    main_window.refresh(player)
end

--- The import window's button: add the preset in the string, selected, and
--- close the window; a string that doesn't import stays, with a message.
function actions.preset.import(player)
    local frame = string_window.get(player)
    local box = frame and common.find_in(frame, "import_string")
    if not box then return end
    local preset, problem, note = string_window.parse(box.text)
    if not preset then
        player.print(problem, { color = { 1, 0.4, 0.4 } })
        return
    end
    if note then player.print(note, { color = { 1, 0.8, 0.4 } }) end
    local tool = tool_of(player)
    presets.select(tool, presets.add(tool, preset.tiles, preset.name, preset.mode, preset.clear, preset.decoratives))
    string_window.close(player)
    refresh(player)
end

--- The Export Preset window's button: the selected preset as a blueprint, in the cursor.
function actions.preset.export_blueprint(player)
    preset_blueprint.export_blueprint(player)
end

--- The preset manager's book button: every preset in a blueprint book, in the cursor.
function actions.preset.export_book(player)
    preset_blueprint.export_book(player)
end

--- The preset bar's list button: open or close the preset manager.
function actions.preset.toggle_manager(player)
    if preset_manager.get(player) then preset_manager.close(player) else preset_manager.open(player) end
    main_window.refresh(player)
end

-- Tile pickers -------------------------------------------------------------

actions.tile = {}

--- A tile picked: the selected preset's tile at that offset. Cleared: the click
--- below decides (a right click clears the tile, shift + right click copies it;
--- the game clears the picker on both), so the picker shows the preset again.
function actions.tile.set(player, element)
    local preset = presets.selected(tool_of(player))
    if not preset then return end
    local offset = element.tags.offset --[[@as integer]]
    local value = element.elem_value --[[@as string|nil]]
    if value then
        preset.tiles[offset] = value
        -- (the export string carries the tiles)
        string_window.refresh(player)
    else
        element.elem_value = common.shown_tile(preset.tiles[offset])
    end
end

--- Whether the player holds a deconstruction planner (from the inventory or the library).
--- @param player LuaPlayer
--- @return boolean
local function holds_deconstruction_planner(player)
    local stack = player.cursor_stack
    if stack and stack.valid_for_read then return stack.is_deconstruction_item end
    local record = player.cursor_record
    return record ~= nil and record.valid and record.type == "deconstruction-planner"
end

--- Clicks on a picker: right click clears it; shift + right click copies its
--- tile, shift + left click pastes the copied tile; a left click holding a
--- deconstruction planner picks the null tile (remove tiles).
function actions.tile.click(player, element, event)
    local tool = tool_of(player)
    local preset = presets.selected(tool)
    if not preset then return end
    local offset = element.tags.offset --[[@as integer]]
    local right = event.button == defines.mouse_button_type.right
    local left = event.button == defines.mouse_button_type.left
    if left and not event.shift and holds_deconstruction_planner(player) then
        preset.tiles[offset] = presets.NULL_TILE
        -- (new pickers: the one clicked would open its popup)
        main_window.refresh_tiles(player)
    elseif event.shift and right then
        tool.copied_tile = preset.tiles[offset]
        element.elem_value = common.shown_tile(preset.tiles[offset])
    elseif event.shift and left then
        if tool.copied_tile then
            preset.tiles[offset] = tool.copied_tile
            -- (new pickers: the one clicked would open its popup)
            main_window.refresh_tiles(player)
        end
    elseif right then
        preset.tiles[offset] = nil
        element.elem_value = nil
    end
    string_window.refresh(player)
end

-- Settings -----------------------------------------------------------------

actions.settings = {}

--- The gear in the configuration window's title bar: open or close the settings window.
function actions.settings.toggle(player)
    if settings_window.get(player) then settings_window.close(player) else settings_window.open(player) end
end

--- A cover slot changed: the cover items, in the slots' order.
function actions.settings.set_cover(player)
    tool_of(player).cover_tiles = settings_window.read_cover(player)
end

--- The Instant build checkbox (development checkouts only).
function actions.settings.set_instant_build(player, element)
    tool_of(player).instant_build = element.state
end

return actions
