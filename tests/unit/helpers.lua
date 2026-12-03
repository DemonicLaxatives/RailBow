--- Shared setup for unit tests that run mod code outside Factorio (plain Lua 5.2+).
---
---   local h = dofile((arg[0]:match("^(.*)/tests/unit/") or ".") .. "/tests/unit/helpers.lua")
---   h.check(cond, "what should hold")   -- prints FAIL lines, counts
---   h.done("checks")                    -- prints "<passed>/<total> checks", exits 1 on failures
---
--- Only modules that don't touch the game at load time can be loaded this way
--- (scripts/pattern.lua, scripts/presets.lua, scripts/masks/).
local helpers = {}

helpers.repo = (arg and arg[0] and arg[0]:match("^(.*)/tests/unit/")) or "."
package.path = helpers.repo .. "/?.lua;" .. package.path

-- Factorio accepts both "a.b" and "a/b" module paths.
local orig_require = require
require = function(name) return orig_require((name:gsub("/", "."))) end

local total, failed = 0, 0

--- @param cond any
--- @param message string
function helpers.check(cond, message)
    total = total + 1
    if not cond then
        failed = failed + 1
        print("FAIL " .. message)
    end
end

--- @param a any
--- @param b any
--- @param message string
function helpers.equal(a, b, message)
    helpers.check(a == b, message .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

--- Number of entries in a table (any keys).
function helpers.count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

--- @param what string
function helpers.done(what)
    print(string.format("%d/%d %s", total - failed, total, what))
    os.exit(failed == 0 and 0 or 1)
end

return helpers
