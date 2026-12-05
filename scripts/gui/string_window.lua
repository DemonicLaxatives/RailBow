--- The export / import window (the preset bar's export and import buttons): the
--- selected preset's exchange string to copy, or a box to paste one into. One at
--- a time: opening the other replaces it (window tag `mode`). Closes with the
--- configuration window.
---
--- Exchange strings are the preset's name, tiles and mode as JSON, encoded the
--- way the game's are (presets.to_exchange); 1.2.5's still import.
---
--- Element names: export_string and export_blueprint (export), import_string and
--- import_confirm (import); railbow_string_window_close.
local common = require("scripts.gui.common")
local presets = require("scripts.presets")

local lib = {}

lib.NAME = common.STRINGS

--- @alias RailBowStringMode "export"|"import"

--- @param player LuaPlayer
--- @return LuaGuiElement|nil
function lib.get(player)
    return player.gui.screen[lib.NAME]
end

--- A preset's exchange string.
--- @param preset RailBowPreset
--- @return string
function lib.encode(preset)
    return helpers.encode_string(helpers.table_to_json(presets.to_exchange(preset))) --[[@as string]]
end

--- The selected preset's exchange string.
--- @param player LuaPlayer
--- @return string
function lib.export_string(player)
    return lib.encode(presets.selected(storage.railbow_tools[player.index]) --[[@as RailBowPreset]])
end

--- The preset in an exchange string, or a message saying what's wrong with it;
--- and the message about tiles left out (that don't exist in this game).
--- @param text string
--- @return RailBowPreset|nil
--- @return LocalisedString|nil  # why it doesn't import
--- @return LocalisedString|nil  # tiles were left out
function lib.parse(text)
    local json = helpers.decode_string(text)
    local data = json and helpers.json_to_table(json)
    if not data then return nil, { "railbow-message.import-not-a-string" } end
    local preset, problem, dropped = presets.from_exchange(data, common.placeable_tile,
        function(name) return prototypes.entity[name] ~= nil end, function(name) return prototypes.decorative[name] ~= nil end)
    if not preset then
        return nil, { problem == "not-a-table" and "railbow-message.import-not-a-table" or "railbow-message.import-missing-fields" }
    end
    return preset, nil, dropped > 0 and { "railbow-message.import-tiles-left-out", dropped } or nil
end

--- Shows the export string again (after another preset was selected).
--- @param player LuaPlayer
function lib.refresh(player)
    local frame = lib.get(player)
    if not (frame and frame.tags.mode == "export") then return end
    local box = common.find_in(frame, "export_string")
    if box then box.text = lib.export_string(player) end
end

--- @param player LuaPlayer
--- @param mode RailBowStringMode
function lib.open(player, mode)
    local old = lib.get(player)
    local location = old and old.location
    if old then old.destroy() end
    local frame = player.gui.screen.add { type = "frame", name = lib.NAME, direction = "vertical", tags = { mode = mode } }
    common.title_bar(frame, { mode == "export" and "titles.export-preset" or "titles.import-preset" }, "railbow_string_window_close")
    local inside = frame.add { type = "frame", direction = "vertical", style = "inside_shallow_frame_with_padding" }
    local content = inside.add { type = "flow", direction = "vertical" }
    content.style.vertical_spacing = 8
    local box = content.add {
        type = "text-box",
        name = mode == "export" and "export_string" or "import_string",
        text = mode == "export" and lib.export_string(player) or "",
    }
    box.style.width = 400
    box.style.height = 120
    box.word_wrap = true
    if mode == "export" then
        box.read_only = true
        box.select_all()
    end
    local buttons = content.add { type = "flow", direction = "horizontal" }
    local filler = buttons.add { type = "empty-widget" }
    filler.style.horizontally_stretchable = true
    if mode == "export" then
        buttons.add {
            type = "button",
            name = "export_blueprint",
            caption = { "button.railbow-export-blueprint" },
            tooltip = { "tooltips.railbow-export-blueprint" },
            tags = { group = "preset", action = "export_blueprint" },
        }
    else
        buttons.add {
            type = "button",
            name = "import_confirm",
            caption = { "button.railbow-import" },
            style = "confirm_button",
            tags = { group = "preset", action = "import" },
        }
    end
    box.focus()

    if location then
        frame.location = location
    else
        common.place_below_main(player, frame, 1)
    end
end

--- @param player LuaPlayer
function lib.close(player)
    local frame = lib.get(player)
    if frame then frame.destroy() end
end

return lib
