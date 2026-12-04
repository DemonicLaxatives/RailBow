--- Routes GUI events to scripts/gui/actions.lua by the element's tags:
--- actions[tags.group][tags.action](player, element, event). A click on a tile
--- picker runs tags.click instead (its action is for the picked value).
local actions = require("scripts.gui.actions")
local common = require("scripts.gui.common")

--- Per event, the element types it's routed for, and the tag naming the action.
local routed = {
    [defines.events.on_gui_click] = {
        ["button"] = "action", ["sprite-button"] = "action", ["label"] = "action",
        ["choose-elem-button"] = "click",
    },
    [defines.events.on_gui_elem_changed] = { ["choose-elem-button"] = "action" },
    [defines.events.on_gui_confirmed] = { ["textfield"] = "action" },
    [defines.events.on_gui_selection_state_changed] = { ["drop-down"] = "action" },
    [defines.events.on_gui_checked_state_changed] = { ["checkbox"] = "action" },
}

--- @param e {name: defines.events, element: LuaGuiElement?, player_index: integer, button: defines.mouse_button_type?}
local function handle(e)
    local element = e.element
    if not (element and element.valid) or element.get_mod() ~= script.mod_name then return end
    local field = routed[e.name] and routed[e.name][element.type]
    if not field then return end
    -- (buttons act on the left button only: a right click on delete doesn't delete)
    if field == "action" and e.name == defines.events.on_gui_click
        and e.button and e.button ~= defines.mouse_button_type.left then
        return
    end
    local tags = element.tags
    local group = actions[tags.group]
    local action = type(group) == "table" and group[tags[field]]
    if not action then return end
    local player = game.get_player(e.player_index)
    if not player then return end
    action(player, element, e)
end

--- Esc or E (or another GUI opening) closes the configuration window, and the
--- others with it.
--- @param e EventData.on_gui_closed
local function on_gui_closed(e)
    local element = e.element
    if not (element and element.valid and element.name == common.MAIN) then return end
    if element.get_mod() ~= script.mod_name then return end
    local player = game.get_player(e.player_index)
    if player then actions.close_all(player) end
end

local events = {}

events.events = {
    [defines.events.on_gui_click] = handle,
    [defines.events.on_gui_elem_changed] = handle,
    [defines.events.on_gui_confirmed] = handle,
    [defines.events.on_gui_selection_state_changed] = handle,
    [defines.events.on_gui_checked_state_changed] = handle,
    [defines.events.on_gui_closed] = on_gui_closed,
}

--- Closes every RailBow window a player has (an update changes what's in them).
--- @param player LuaPlayer
function events.close_windows(player)
    for _, name in ipairs(common.WINDOWS) do
        local frame = player.gui.screen[name]
        if frame then frame.destroy() end
    end
    for _, name in ipairs(common.OLD_WINDOWS) do
        local frame = player.gui.screen[name]
        if frame then frame.destroy() end
    end
end

return events
