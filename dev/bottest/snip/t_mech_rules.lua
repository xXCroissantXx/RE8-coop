-- t_mech_rules.lua (dev test): Heisenberg's mech fight, the player he doesn't grab. His last move takes one player out of their mech and the
-- story goes on on foot (c02_7_Main 300); the other one sat on in theirs (bots 2026-12-23).
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local X, S = coop8_mech_leave, coop8_mech_say
if not X or not S then return "FAIL coop8_mech_leave / coop8_mech_say missing" end
--   X(riding, story step, held by an event or a grab, how long it has been so)
want("the fight in the mechs", X(true, "200", false, 9), false)
want("on foot, still riding", X(true, "300", false, 2), true)
want("just now: a moment for our own scene to begin", X(true, "300", false, 0.5), false)
want("our own scene takes us out", X(true, "300", true, 9), false)
want("later steps too", X(true, "400", false, 2), true)
want("already out", X(false, "300", false, 9), false)
want("no such story here", X(true, nil, false, 9), false)
--   S(riding, what was said, how long ago) -> the word, or nil
want("got in", S(true, nil, 99), "wmech 1")
want("said, a moment ago", S(true, true, 3), nil)
want("said again", S(true, true, 11), "wmech 1")
want("got out", S(false, true, 1), "wmech 0")
local H = coop8_mech_hello or function() return "missing" end      -- (a friend back on foot after a crash in the mech: told so)
want("hello, riding", H(true), "wmech 1")
want("hello, on foot", H(false), "wmech 0")
want("never rode: nothing", S(false, nil, 99), nil)
want("out, said: nothing more", S(false, false, 99), nil)
-- a party: to the one he threw out
local W = coop8_mech_whom
if not W then return "FAIL coop8_mech_whom missing" end
want("two players", W(1, { true }), 1)
want("friend 2 was thrown out", W(2, { true, true }), 2)
want("who has left since", W(3, { true, true }), 1)
want("nobody seen", W(nil, { true }), 1)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
