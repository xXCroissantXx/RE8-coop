-- t_gift_back.lua (dev test, audit 2026-12-18, C8): a discard or gift taken out of our bag comes back when the friend's
-- game doesn't take it: after DROP_WAIT s with the friend here, or (new) after ABSENT_BACK s with the friend gone - it
-- waited only while the friend was here, so with a friend who never came back it was lost.
local f = coop8_items_out_back
if not f then return "FAIL coop8_items_out_back missing" end
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
-- f(got, waited with the friend here, s the friend was away, wait) -> back?
want("taken by the friend", f(true, 100, 1000, 20), false)
want("friend here, not long", f(false, 5, 0, 20), false)
want("friend here, too long", f(false, 21, 0, 20), true)
want("friend gone a moment", f(false, 5, 30, 20), false)
want("friend gone 2 min", f(false, 5, 121, 20), true)
return #bad == 0 and "PASS 5 cases" or ("FAIL " .. table.concat(bad, "; "))
