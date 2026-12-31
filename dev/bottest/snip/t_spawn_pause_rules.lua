-- t_spawn_pause_rules.lua: a spawn point held back by a pause of ours (a menu, the bag, a close-up) goes on in co-op; the System pause (a load, a failed save) still holds it
local bad, n = {}, 0
local function is(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", wanted " .. tostring(want) end end
local f = coop8_nopause_spawn
is("bag open, with a friend", f(32, true), true)
is("pause menu open, with a friend", f(1, true), true)
is("both", f(33, true), true)
is("bag open, alone", f(32, false), false)
is("bag open, no session known", f(32, nil), false)
is("nothing paused: nothing to do", f(0, true), false)
is("System pause", f(256, true), false)
is("System pause and the bag", f(256 | 32, true), false)
is("bits unknown", f(nil, true), false)
is("a room loading (InGameFull for a moment)", coop8_nopause_spawn(2, true, false), false)
is("a room loading while a note is read", coop8_nopause_spawn(34, true, false), false)
is("the save screen", coop8_nopause_spawn(2, true, true), true)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
