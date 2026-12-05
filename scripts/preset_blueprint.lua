--- Presets as blueprints, as in Bézierio: the selected preset as a blueprint (the
--- Export Preset window's button), every preset in a blueprint book (the preset
--- manager's button), and back (the preset bar's import button, while the player
--- holds such a blueprint or book). Game-only.
---
--- A preset's blueprint is a straight rail heading north, with a rail signal
--- on its east side for trains going north, and the tiles the preset lays
--- around it for them (the left of travel on the west, as in the window). The
--- rail carries the preset's exchange string as a
--- `railbow` tag; importing reads it from every blueprint in what the player
--- holds (books in books too), from the inventory or the blueprint library.
local pattern = require("scripts.pattern")
local presets = require("scripts.presets")
local common = require("scripts.gui.common")
local string_window = require("scripts.gui.string_window")

local lib = {}

lib.BOOK_LABEL = "RailBow presets"
lib.NOTE =
"A RailBow preset. To add it to your presets, hold this blueprint (or its book) and click the import button in RailBow's window."
--- How many entities of a blueprint are looked at for the tag (the rail carries
--- it; a few more in case the blueprint was edited).
lib.TAG_SEARCH = 20
--- How deep books in books are opened.
lib.MAX_DEPTH = 10
--- The rail's position in the blueprint (rails sit on the 2 tile grid), and the
--- signal's beside it: east, for trains going north.
local RAIL = { x = 1, y = 1 }
local SIGNAL = { x = 2.5, y = 0.5 }

--- @param player LuaPlayer
--- @return RailBowSelectionTool
local function tool_of(player)
    return storage.railbow_tools[player.index]
end

--- Fills a blueprint item with a preset's rail and tiles.
--- @param stack LuaItemStack
--- @param preset RailBowPreset
local function fill(stack, preset)
    local acc = pattern.new()
    pattern.add_rail(acc, "straight-rail", defines.direction.north, RAIL.x + 0.5, RAIL.y + 0.5, pattern.DRIVE.reversed)
    -- (a tile from a mod since removed can't go in a blueprint)
    local usable = presets.usable_tiles(preset.tiles, common.placeable_tile)
    local tiles = {}
    for _, t in ipairs(pattern.pick(acc, usable, 1, #acc.cells, preset.mode)) do
        -- (the null tile isn't laid: nothing to show)
        if t.name ~= presets.NULL_TILE then
            tiles[#tiles + 1] = { name = t.name, position = { x = math.floor(t.position.x), y = math.floor(t.position.y) } }
        end
    end
    stack.set_blueprint_entities { {
        entity_number = 1,
        name = "straight-rail",
        position = RAIL,
        direction = defines.direction.north,
        tags = { railbow = { preset = string_window.encode(preset) } },
    }, {
        entity_number = 2,
        name = "rail-signal",
        position = SIGNAL,
        direction = defines.direction.south,
    } }
    stack.set_blueprint_tiles(tiles)
    stack.preview_icons = { { index = 1, signal = { type = "item", name = "rail" } } }
    stack.label = preset.name
    stack.blueprint_description = lib.NOTE
end

--- An empty item of `name` in the player's cursor (nil: the cursor can't be
--- cleared, the inventory full).
--- @param player LuaPlayer
--- @param name string
--- @return LuaItemStack|nil
local function in_cursor(player, name)
    local stack = player.cursor_stack
    if stack and player.clear_cursor() and stack.set_stack { name = name, count = 1 } then return stack end
    return nil
end

--- The selected preset as a blueprint, in the player's cursor.
--- @param player LuaPlayer
function lib.export_blueprint(player)
    local preset = presets.selected(tool_of(player))
    if not preset then return end
    local stack = in_cursor(player, "blueprint")
    if not stack then
        player.print({ "railbow-message.blueprint-cursor" })
        return
    end
    fill(stack, preset)
    player.print({ "railbow-message.preset-blueprint-exported", preset.name })
end

--- Every preset in a blueprint book, in the player's cursor.
--- @param player LuaPlayer
function lib.export_book(player)
    local stack = in_cursor(player, "blueprint-book")
    if not stack then
        player.print({ "railbow-message.blueprint-cursor" })
        return
    end
    stack.label = lib.BOOK_LABEL
    local book = stack.get_inventory(defines.inventory.item_main) --[[@as LuaInventory]]
    local scratch = game.create_inventory(1)
    local list = tool_of(player).presets
    for _, preset in ipairs(list) do
        local item = scratch[1]
        item.set_stack { name = "blueprint", count = 1 }
        fill(item, preset)
        book.insert(item)
        item.clear()
    end
    scratch.destroy()
    player.print({ "railbow-message.preset-book-exported", #list })
end

--- The exchange string a blueprint carries, if any.
--- @param bp LuaItemStack|LuaRecord
--- @return string|nil
local function preset_tag(bp)
    if not bp.is_blueprint_setup() then return nil end
    for i = 1, math.min(bp.get_blueprint_entity_count(), lib.TAG_SEARCH) do
        local tag = bp.get_blueprint_entity_tag(i, "railbow")
        if type(tag) == "table" and type(tag.preset) == "string" then return tag.preset end
    end
    return nil
end

--- The blueprints in an item or library record: itself, or a book's, in order.
--- @param item LuaItemStack|LuaRecord
--- @param out (LuaItemStack|LuaRecord)[]
--- @param depth integer
local function blueprints_in(item, out, depth)
    if depth > lib.MAX_DEPTH then return end
    if item.object_name == "LuaRecord" then
        if item.type == "blueprint" then
            out[#out + 1] = item
        elseif item.type == "blueprint-book" then
            local contents = item.contents
            for i = 1, item.contents_size or 0 do
                if contents[i] then blueprints_in(contents[i], out, depth + 1) end
            end
        end
        return
    end
    if not item.valid_for_read then return end
    if item.is_blueprint then
        out[#out + 1] = item
    elseif item.is_blueprint_book then
        local inventory = item.get_inventory(defines.inventory.item_main)
        if not inventory then return end
        for i = 1, #inventory do blueprints_in(inventory[i], out, depth + 1) end
    end
end

--- The exchange strings in what the player holds: a blueprint or book in the
--- cursor, or one from the blueprint library.
--- @param player LuaPlayer
--- @return string[]
local function held_strings(player)
    local item
    local stack = player.cursor_stack
    if stack and stack.valid_for_read then
        item = stack
    elseif player.cursor_record and player.cursor_record.valid then
        item = player.cursor_record
    end
    local out = {}
    if not item then return out end
    local list = {}
    blueprints_in(item, list, 0)
    for _, bp in ipairs(list) do out[#out + 1] = preset_tag(bp) end
    return out
end

--- Whether what the player holds carries a preset.
--- @param player LuaPlayer
--- @return boolean
function lib.holds_presets(player)
    return #held_strings(player) > 0
end

--- Adds every preset in what the player holds, the last one selected, and says
--- how it went in the chat.
--- @param player LuaPlayer
function lib.import(player)
    local tool = tool_of(player)
    local imported, dropped = 0, 0
    for _, text in ipairs(held_strings(player)) do
        local preset, _, note = string_window.parse(text)
        if preset then
            presets.select(tool, presets.add(tool, preset.tiles, preset.name, preset.mode, preset.clear, preset.decoratives))
            imported = imported + 1
            if note then dropped = dropped + 1 end
        end
    end
    player.print({ "railbow-message.preset-blueprints-imported", imported })
    if dropped > 0 then player.print({ "railbow-message.preset-blueprints-tiles-left-out", dropped }, { color = { 1, 0.8, 0.4 } }) end
end

return lib
