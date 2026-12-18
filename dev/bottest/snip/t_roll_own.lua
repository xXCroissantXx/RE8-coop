-- t_roll_own.lua (dev test, audit 2026-12-18, C5): a placement that rolls its item at random can hold Lei here and
-- ammo in the friend's game; the friend's ammo pick-up took our Lei out of our world. Our placement's own item is
-- judged too: Lei / a treasure here stays for us.
local f = coop8_items_keep_mine
if not f then return "FAIL coop8_items_keep_mine missing" end
local own = function(x) return x == 111 end          -- 111: Lei here; 222: ammo
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) end end
want("Lei here, ammo there", f(111, 222, own), true)
want("ammo both", f(222, 222, own), false)
want("unknown here", f(nil, 222, own), false)
want("nothing rolled here (0)", f(0, 222, own), false)
want("other non-own item here", f(333, 222, own), false)
return #bad == 0 and "PASS 5 cases" or ("FAIL " .. table.concat(bad, "; "))
