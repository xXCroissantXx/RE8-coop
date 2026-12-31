-- t_pause_left_rules.lua: the pause of a note or item whose object was switched off with its room is let go once no screen is up; any other stays
local bad, n = {}, 0
local function is(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", wanted " .. tostring(want) end end
local f = coop8_nopause_left         -- (linked, its bit still on, its object runs, a screen is up, s since first seen so) -> "release" / "off" / "forget" / nil
is("the note is there, being read", f(true, true, true, true, nil), nil)
is("read and closed: the bit is off", f(true, false, true, false, nil), "forget")
is("the bit is off, object gone too", f(true, false, false, false, 3), "forget")
is("just switched off", f(true, true, false, false, nil), "off")
is("off for half a second", f(true, true, false, false, 0.5), "off")
is("off for over a second", f(true, true, false, false, 1.1), "release")
is("off, but its page is still being read", f(true, true, false, true, 9), nil)
is("closed but there: it lets go itself", f(true, true, true, false, 9), nil)
is("alone: the game's own business", f(false, true, false, false, 9), nil)
is("which bits a call added: none", coop8_nopause_added(2, 2), nil)
is("one", coop8_nopause_added(0, 32), 5)
is("one beside another", coop8_nopause_added(2, 34), 5)
is("the System bit is never ours", coop8_nopause_added(0, 256), nil)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
