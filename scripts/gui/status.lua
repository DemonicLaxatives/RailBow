--- The main window's status line: what the player's selections are doing, with
--- a loading bar while one is worked on. scripts/calculator.lua updates it every
--- tick while there's work; scripts/selection.lua when it queues some.
local common = require("scripts.gui.common")
local progress = require("scripts.progress")

local status = {}

--- What the player's first calculation in the queue is doing. (It's always being
--- worked on: every player with calculations gets a share of each tick.)
--- @param player_index integer
--- @return LocalisedString caption
--- @return number|nil value  # the loading bar's (nil: no bar)
function status.of(player_index)
    local queue = storage.railbow_calculation_queue or {}
    for _, calculation in ipairs(queue) do
        if calculation.player_index == player_index then
            local fraction = progress.fraction(calculation.rail_cost, calculation.rail_cost_done,
                #calculation.acc.cells, calculation.next_cell - 1, progress.CELL_COST)
            return { "railbow-status.working", math.floor(fraction * 100) }, fraction
        end
    end
    return { "railbow-status.ready" }, nil
end

--- @param parent LuaGuiElement
function status.add(parent)
    local line = parent.add { type = "flow", name = "status_line", direction = "horizontal" }
    line.style.vertical_align = "center"
    line.style.horizontal_spacing = 12
    line.style.top_margin = 4
    local label = line.add { type = "label", name = "status_label" }
    label.style.minimal_width = 160
    local bar = line.add { type = "progressbar", name = "status_bar", value = 0 }
    bar.style.horizontally_stretchable = true
end

--- @param player LuaPlayer
function status.update(player)
    local window = player.gui.screen[common.MAIN]
    if not window then return end
    local label = common.find_in(window, "status_label")
    local bar = common.find_in(window, "status_bar")
    if not (label and bar) then return end
    local caption, value = status.of(player.index)
    label.caption = caption
    bar.visible = value ~= nil
    if value then bar.value = value end
end

--- Every connected player's.
function status.update_all()
    for _, player in pairs(game.connected_players) do status.update(player) end
end

return status
