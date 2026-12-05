--- Test hooks for the game test scenarios (tests/railbow-test). Only registered
--- while the railbow-test mod is active, so normal games never expose them.
---
--- Scripts can't click GUI elements, drag a selection tool or press a custom
--- input, so the scenarios call these instead: each does what the engine does
--- before raising the event (flipping an auto_toggle button, setting a picker)
--- and then raises the mod's real handler with the event the engine would send.
local dev = { events = {} }
if not script.active_mods["railbow-test"] then return dev end
local presets = require("scripts.presets")
local string_window = require("scripts.gui.string_window")
-- (the scenarios expect a new player to have only "Default"; see builtin_presets.
-- Only in them: a world of your own, with the test mod on to record portal
-- scenes, keeps the built-in presets)
presets.with_builtin = script.level.mod_name ~= "railbow-test"

--- Depth first: the first element named `name` under `root` (root included).
--- @param root LuaGuiElement
--- @param name string
--- @return LuaGuiElement|nil
local function find_named(root, name)
    if root.name == name then return root end
    for _, child in pairs(root.children) do
        local found = find_named(child, name)
        if found then return found end
    end
end

--- An element by name, or by a path of names (each searched under the one
--- before: {"railbow_string_window", "railbow_string_window_close"}), in the player's screen GUI and
--- the top-left button bar.
--- @param player_index integer
--- @param path string|string[]
--- @return LuaGuiElement
local function find(player_index, path)
    local player = game.get_player(player_index) --[[@as LuaPlayer]]
    if type(path) == "string" then path = { path } end
    for _, root in ipairs({ player.gui.screen, player.gui.top, player.gui.left }) do
        local element = root --[[@as LuaGuiElement?]]
        for _, name in ipairs(path) do
            element = element and find_named(element, name)
        end
        if element then return element end
    end
    error("No GUI element at " .. table.concat(path, "/"))
end

--- Raises the mod's handler (all of them, through the event handler) for an event.
local function raise(id, data)
    data.name = id
    data.tick = game.tick
    local handler = script.get_event_handler(id)
    if handler then handler(data) end
end

remote.add_interface("railbow-dev", {
    --- A click as the player makes it (left button unless given; shift if asked).
    --- Nothing on a disabled element, as the engine allows none.
    click = function(player_index, path, button, shift)
        local element = find(player_index, path)
        if not element.enabled then return false end
        local is_button = element.type == "button" or element.type == "sprite-button"
        if is_button and element.auto_toggle and (button or defines.mouse_button_type.left) == defines.mouse_button_type.left then
            element.toggled = not element.toggled
        end
        raise(defines.events.on_gui_click, {
            player_index = player_index, element = element,
            button = button or defines.mouse_button_type.left,
            alt = false, control = false, shift = shift or false,
        })
        return true
    end,
    --- A choose-elem button set (nil: cleared).
    set_elem = function(player_index, path, value)
        local element = find(player_index, path)
        element.elem_value = value
        raise(defines.events.on_gui_elem_changed, { player_index = player_index, element = element })
    end,
    --- Text typed into a text field and confirmed with Enter.
    set_text = function(player_index, path, text)
        local element = find(player_index, path)
        element.text = text
        raise(defines.events.on_gui_confirmed, { player_index = player_index, element = element,
            alt = false, control = false, shift = false })
    end,
    --- Text typed into a text box (no event: the import button reads it).
    type_text = function(player_index, path, text)
        find(player_index, path).text = text
    end,
    --- A drop-down's item picked (by index).
    select_item = function(player_index, path, index)
        local element = find(player_index, path)
        element.selected_index = index
        raise(defines.events.on_gui_selection_state_changed, { player_index = player_index, element = element })
    end,
    --- A radio button or checkbox clicked.
    set_checked = function(player_index, path, state)
        local element = find(player_index, path)
        element.state = state
        raise(defines.events.on_gui_checked_state_changed, { player_index = player_index, element = element })
    end,
    --- The game closing what the player has open (E or Escape).
    close_opened = function(player_index)
        local player = game.get_player(player_index) --[[@as LuaPlayer]]
        local element = player.opened
        if type(element) ~= "userdata" or element.object_name ~= "LuaGuiElement" then return false end
        -- (the engine raises on_gui_closed for this itself, as for E)
        player.opened = nil
        return true
    end,
    --- Whether an element exists; its properties, if it does.
    element = function(player_index, path)
        local ok, element = pcall(find, player_index, path)
        if not ok or not element then return nil end
        local props = { name = element.name, type = element.type, enabled = element.enabled, visible = element.visible }
        if element.type == "choose-elem-button" then props.elem_value = element.elem_value end
        if element.type == "textfield" or element.type == "text-box" then props.text = element.text end
        if element.type == "radiobutton" or element.type == "checkbox" then props.state = element.state end
        if element.type == "button" or element.type == "sprite-button" then props.toggled = element.toggled; props.caption = element.caption end
        if element.type == "label" then props.caption = element.caption; props.style = element.style.name end
        if element.type == "drop-down" then props.items = element.items; props.selected_index = element.selected_index end
        if element.type == "progressbar" then props.value = element.value end
        props.tags = element.tags
        return props
    end,
    --- A selection with an item (the RailBow selection tool unless given) over these entities.
    select = function(player_index, entities, item, alt)
        local player = game.get_player(player_index) --[[@as LuaPlayer]]
        raise(alt and defines.events.on_player_alt_selected_area or defines.events.on_player_selected_area, {
            player_index = player_index, surface = player.surface,
            area = { left_top = { x = 0, y = 0 }, right_bottom = { x = 0, y = 0 } },
            item = item or "railbow-selection-tool", quality = "normal",
            entities = entities, tiles = {},
        })
    end,
    --- The shortcut bar button.
    shortcut = function(player_index)
        raise(defines.events.on_lua_shortcut, { player_index = player_index, prototype_name = "railbow-get-selection-tool" })
    end,
    --- The custom input (Get RailBow selection tool).
    custom_input = function(player_index)
        raise("railbow-get-selection-tool", { player_index = player_index, input_name = "railbow-get-selection-tool",
            cursor_position = { x = 0, y = 0 } })
    end,
    --- The game removing a player / creating one.
    player_removed = function(player_index)
        raise(defines.events.on_player_removed, { player_index = player_index })
    end,
    player_created = function(player_index)
        raise(defines.events.on_player_created, { player_index = player_index })
    end,
    --- Whether new players get the built-in presets (off in the scenarios).
    builtin_presets = function(on)
        presets.with_builtin = on
    end,
    --- Changes a mod setting (only RailBow may change its own): a map setting,
    --- or with a player index, that player's.
    set_setting = function(name, value, player_index)
        if player_index then
            game.get_player(player_index).mod_settings[name] = { value = value }
        else
            settings.global[name] = { value = value }
        end
    end,
    --- A player's presets and settings (a copy).
    tool = function(player_index)
        return storage.railbow_tools[player_index]
    end,
    set_tool = function(player_index, tool)
        storage.railbow_tools[player_index] = tool
    end,
    --- A preset's exchange string, and the preset in one (nil if it doesn't import).
    encode_preset = function(preset) return string_window.encode(preset) end,
    parse_preset = function(text) return (string_window.parse(text)) end,
    --- The calculations waiting or in progress.
    queue_length = function()
        return #storage.railbow_calculation_queue
    end,
    --- The whole of storage, and replacing it (the save migration test).
    storage = function()
        return storage
    end,
    set_storage = function(new)
        for k in pairs(storage) do storage[k] = nil end
        for k, v in pairs(new) do storage[k] = v end
    end,
})

return dev
