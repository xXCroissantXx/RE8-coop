-- t_supply_send.lua (dev test, audit 2026-12-18, C10): with "Supplies: Each your own" set here, our supply pick-ups
-- aren't sent (a friend set to "One shared world" took them out of their world: one-way). Key items still are.
local f = coop8_items_send_pick
if not f then return "FAIL coop8_items_send_pick missing" end
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) end end
want("supply, shared", f(true, true), true)
want("supply, each your own", f(true, false), false)
want("key item, each your own", f(false, false), true)
want("key item, shared", f(false, true), true)
return #bad == 0 and "PASS 4 cases" or ("FAIL " .. table.concat(bad, "; "))
