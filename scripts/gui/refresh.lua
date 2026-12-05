--- Every RailBow window that shows presets, again (after they changed).
local clear_window = require("scripts.gui.clear_window")
local decoratives_window = require("scripts.gui.decoratives_window")
local main_window = require("scripts.gui.main_window")
local preset_manager = require("scripts.gui.preset_manager")
local string_window = require("scripts.gui.string_window")

--- @param player LuaPlayer
return function(player)
    main_window.refresh(player)
    preset_manager.refresh(player)
    string_window.refresh(player)
    clear_window.refresh(player)
    decoratives_window.refresh(player)
end
