local handler = require("__core__.lualib.event_handler")
local mod_gui = require("mod-gui")
local gui_events = require("scripts.gui.events")
local names = require("scripts.names")
local presets = require("scripts.presets")
local common = require("scripts.gui.common")
local status = require("scripts.gui.status")

-- storage.railbow_tools: RailBowSelectionTool by player index (scripts/presets.lua)
-- storage.railbow_calculation_queue: RailBowCalculation[] (scripts/selection.lua)

--- @param player LuaPlayer|nil
local function initialize_player(player)
    if not player then return end
    local tool = storage.railbow_tools[player.index]
    if tool then
        presets.repair(tool)
    else
        local keys
        tool, keys = presets.new_tool(presets.with_builtin and common.placeable_tile or nil)
        storage.railbow_tools[player.index] = tool
        for i, key in ipairs(keys) do names.translate(player, tool.presets[i], { "railbow-preset-name." .. key }) end
    end
end

--- The RailBow button in the top-left mod button bar: opens and closes the
--- configuration window (scripts/gui/). (Up to 1.2.x it had no tags.)
--- @param player LuaPlayer|nil
local function create_button(player)
    if not player then return end
    local button_flow = mod_gui.get_button_flow(player)
    local tags = { group = "window", action = "toggle" }
    local button = button_flow.railbow_button
    if button then
        button.tags = tags
    else
        button_flow.add{
            type = "sprite-button",
            name = "railbow_button",
            sprite = "item/railbow-selection-tool",
            tooltip = {"tooltips.railbow-open-gui"},
            style = mod_gui.button_style,
            tags = tags,
        }
    end
end

local function on_player_created(e)
    local player = game.get_player(e.player_index)
    initialize_player(player)
    create_button(player)
end

--- A removed player's tool goes, and so do their calculations.
local function on_player_removed(e)
    storage.railbow_tools[e.player_index] = nil
    local queue = storage.railbow_calculation_queue
    for i = #queue, 1, -1 do
        if queue[i].player_index == e.player_index then
            table.remove(queue, i)
        end
    end
    status.update_all()
end

local function on_init()
    storage.railbow_tools = {}
    storage.railbow_calculation_queue = {}
    for _, player in pairs(game.players) do
        initialize_player(player)
        create_button(player)
    end
end

--- After an update (or any mod change): calculations still queued are dropped
--- (an older version's are in another format; they take moments to redo),
--- every player's tool is checked, and RailBow's windows are closed (what's in
--- them may have changed).
local function on_configuration_changed()
    storage.railbow_tools = storage.railbow_tools or {}
    for _, calculation in pairs(storage.railbow_calculation_queue or {}) do
        -- (up to 1.2.5, each held a script inventory)
        local inventory = calculation.inventory
        if inventory and inventory.valid then inventory.destroy() end
    end
    storage.railbow_calculation_queue = {}
    for _, tool in pairs(storage.railbow_tools) do
        presets.repair(tool)
    end
    for _, player in pairs(game.players) do
        gui_events.close_windows(player)
        initialize_player(player)
        create_button(player)
    end
end

local control = {}

control.on_init = on_init
control.on_configuration_changed = on_configuration_changed

control.events = {
    [defines.events.on_player_created] = on_player_created,
    [defines.events.on_player_removed] = on_player_removed,
}

handler.add_libraries({
    control,
    require("scripts.shortcut"),
    require("scripts.selection"),
    gui_events,
    names,
    require("scripts.calculator"),
    require("scripts.dev"),
})
