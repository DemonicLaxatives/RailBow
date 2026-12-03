local gui_elements = require("scripts.gui_elements")
local presets = require("scripts.presets")

local lib = {}

--- @param player LuaPlayer
--- @return LuaGuiElement
local function preset_list(player)
    return player.gui.screen.railbow_window.configuration_flow.selection_frame.preset_list
end

--- Adds a preset (empty without tiles) and its row in the list.
--- @param player LuaPlayer
--- @param tiles table<integer, string>|nil
--- @param preset_name string|nil
--- @param mode string|nil
function lib.add_preset(player, tiles, preset_name, mode)
    local index = presets.add(storage.railbow_tools[player.index], tiles, preset_name, mode)
    gui_elements.preset_selector(preset_list(player), index)
end

--- @param flow LuaGuiElement
function lib.open_preset(flow)
    if flow.tile_selection_frame then
        flow.tile_selection_frame.destroy()
    end
    local tile_selection_frame = gui_elements.tile_selection_frame(flow)
    gui_elements.elem_choose_header(tile_selection_frame)
    gui_elements.choose_elem_table(tile_selection_frame)

    local player = game.get_player(flow.player_index)
    if not player then return end
    local buttons = player.gui.screen.railbow_window.configuration_flow.selection_frame.header
    buttons.copy_preset_button.enabled = true
    buttons.export_preset_button.enabled = true
end

--- @param player LuaPlayer
function lib.close_preset(player)
    local railbow_tool = storage.railbow_tools[player.index]
    local conf = player.gui.screen.railbow_window.configuration_flow
    if conf.tile_selection_frame then
        conf.tile_selection_frame.destroy()
    end
    railbow_tool.opened_preset = nil

    local buttons = conf.selection_frame.header
    buttons.copy_preset_button.enabled = false
    buttons.export_preset_button.enabled = false
end

--- @param player LuaPlayer
--- @param index integer
function lib.change_selected_preset(player, index)
    local railbow_tool = storage.railbow_tools[player.index]
    local gui_list = preset_list(player)
    local old = gui_list["preset_flow_" .. railbow_tool.selected_preset]
    if old then old.preset_selection.state = false end
    gui_list["preset_flow_" .. index].preset_selection.state = true
    railbow_tool.selected_preset = index
end

--- Opening a preset (its button toggled on) also selects it; toggling it off closes it.
--- @param player LuaPlayer
--- @param index integer
--- @param toggled boolean
function lib.change_opened_preset(player, index, toggled)
    local railbow_tool = storage.railbow_tools[player.index]

    local conflow = player.gui.screen.railbow_window.configuration_flow

    local previous_index = railbow_tool.opened_preset
    if not toggled then
        lib.close_preset(player)
        return
    end
    railbow_tool.opened_preset = index
    lib.change_selected_preset(player, index)
    if not previous_index then
        lib.open_preset(conflow)
        return
    end

    local old_flow = conflow.selection_frame.preset_list["preset_flow_" .. previous_index]
    if old_flow and previous_index ~= index then
        old_flow.preset_button.toggled = false
    end

    if not railbow_tool.presets[index].tiles then
        railbow_tool.presets[index].tiles = {}
    end

    local opened_tiles = railbow_tool.presets[index].tiles
    local frame = conflow.tile_selection_frame

    frame.header.preset_name.text = railbow_tool.presets[index].name

    for _, element in pairs(frame.table.children) do
        if string.find(element.name, "tile_selector_") then
            local index_ = tonumber(element.name:match("([+-]?%d+)$"))
            if index_ then
                local status, _ = pcall(function()
                    element.elem_value = opened_tiles[index_]
                end)
                if not status then
                    player.print("[color=red]Error: Invalid tile in preset, defaulting to nil.[/color]")
                    element.elem_value = nil
                    opened_tiles[index_] = nil
                end
            end
        end
    end
end

--- Deletes the open preset (never the last one).
--- @param player LuaPlayer
function lib.delete_preset(player)
    local railbow_tool = storage.railbow_tools[player.index]
    local opened_preset = railbow_tool.opened_preset
    if not opened_preset then return end

    if #railbow_tool.presets == 1 then
        player.print("You can't delete the last preset.")
        return
    end

    presets.delete(railbow_tool, opened_preset)
    lib.close_preset(player)
    gui_elements.populate_preset_list(preset_list(player))
end

--- Adds a copy of the open preset.
--- @param player LuaPlayer
function lib.copy_preset(player)
    local railbow_tool = storage.railbow_tools[player.index]
    local opened_preset = railbow_tool.opened_preset
    if not opened_preset then return end
    local index = presets.copy(railbow_tool, opened_preset)
    if index then
        gui_elements.preset_selector(preset_list(player), index)
    end
end

--- Clicks on a tile picker: right click clears it; shift + right click copies its
--- tile, shift + left click pastes the copied tile.
--- @return boolean  # the window needs redrawing
function lib.tile_selector_clicked(event)
    local element = event.element
    local player_index = event.player_index
    local player = game.get_player(player_index)
    if not player then return false end
    if not element.name:find("tile_selector_") then return false end

    local index = tonumber(element.name:match("([+-]?%d+)$"))
    if not index then return false end

    local railbow_tool = storage.railbow_tools[player_index]
    local preset = railbow_tool.presets[railbow_tool.opened_preset]
    if not preset then return false end
    local window = player.gui.screen.railbow_window
    local frame = window.configuration_flow.tile_selection_frame
    local selector = frame.table["tile_selector_" .. index]
    if event.shift then
        if event.button == defines.mouse_button_type.right then
            railbow_tool.copied_tile = preset.tiles[index]
            selector.elem_value = railbow_tool.copied_tile
        elseif event.button == defines.mouse_button_type.left then
            if railbow_tool.copied_tile then
                preset.tiles[index] = railbow_tool.copied_tile
                selector.elem_value = railbow_tool.copied_tile
                return true
            end
        end
    else
        if event.button == defines.mouse_button_type.right then
            preset.tiles[index] = nil
            selector.elem_value = nil
        end
    end
    return false
end

--- Adds the preset in the import window's text box.
--- @param player LuaPlayer
--- @return boolean  # imported
function lib.import_preset(player)
    local import_string = player.gui.screen.import_string_window.import_string_flow.import_string_input.text
    local json = helpers.decode_string(import_string)
    if not json then
        player.print("[color=red]Error: Invalid import string, not a json.[/color]")
        return false
    end
    local preset, problem, dropped = presets.from_exchange(helpers.json_to_table(json), function(name)
        return prototypes.tile[name] ~= nil
    end)
    if not preset then
        if problem == "not-a-table" then
            player.print("[color=red]Error: Invalid import string, not a table.[/color]")
        else
            player.print("[color=red]Error: Invalid import string, missing fields.[/color]")
        end
        return false
    end
    if dropped > 0 then
        player.print("[color=red]Error: Invalid tile in preset, defaulting to nil.[/color]")
    end
    lib.add_preset(player, preset.tiles, preset.name, preset.mode)
    return true
end

return lib
