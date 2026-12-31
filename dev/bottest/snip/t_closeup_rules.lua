-- t_closeup_rules.lua: a pick-up's close-up whose item was switched off or is gone (we were carried off to another room) is ended, any other is left alone
local bad, n = {}, 0
local function is(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", wanted " .. tostring(want) end end
local f = coop8_nopause_closeup      -- (linked, is there one, its item runs, a screen is up, s since it was first seen off) -> "end" / "off" (count) / nil
is("its item is there", f(true, true, true, false, nil), nil)
is("just switched off", f(true, true, false, false, nil), "off")
is("off for half a second", f(true, true, false, false, 0.5), "off")
is("off for over a second", f(true, true, false, false, 1.1), "end")
is("on again after half a second", f(true, true, true, false, 0.5), nil)
is("looked at out of the bag", f(true, true, false, true, 5), nil)
is("no close-up", f(true, false, false, false, 5), nil)
is("alone", f(false, true, false, false, 5), nil)
-- the item: destroyed counts as switched off
local go = { call = function(_, m) if m == "get_Valid" then return true elseif m == "get_Update" then return true end end }
local off = { call = function(_, m) if m == "get_Valid" then return true elseif m == "get_Update" then return false end end }
local dead = { call = function(_, m) if m == "get_Valid" then return false end error("a freed object was asked for " .. m) end }
is("runs", coop8_nopause_runs(go), true)
is("switched off", coop8_nopause_runs(off), false)
is("destroyed", coop8_nopause_runs(dead), false)
is("no object at all", coop8_nopause_runs(nil), false)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
