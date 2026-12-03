local handler = require("__core__.lualib.event_handler")
local mod_gui = require("mod-gui")
local presets = require("scripts.presets")

-- storage.railbow_tools: RailBowSelectionTool by player index (scripts/presets.lua)
-- storage.railbow_calculation_queue: RailBowCalculation[] (scripts/selection.lua)

--- @param player LuaPlayer|nil
local function initialize_player(player)
    if not player then return end
    local tool = storage.railbow_tools[player.index]
    if tool then
        presets.repair(tool)
    else
        storage.railbow_tools[player.index] = presets.new_tool()
    end
end

--- The RailBow button in the top-left mod button bar.
--- @param player LuaPlayer|nil
local function create_button(player)
    if not player then return end
    local button_flow = mod_gui.get_button_flow(player)
    if not button_flow.railbow_button then
        button_flow.add{
            type = "sprite-button",
            name = "railbow_button",
            sprite = "item/railbow-selection-tool",
            tooltip = {"tooltips.railbow-open-gui"},
            style = mod_gui.button_style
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
--- (an older version's are in another format; they take moments to redo), and
--- every player's tool is checked.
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
    require("scripts.gui"),
    require("scripts.calculator"),
    require("scripts.dev"),
})
