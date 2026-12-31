-- t_move_refused.lua (dev only, also without a game: ruletest.py enemies t_move_refused): a move the mod ended that is still there
local n, bad = 0, {} local function is(what, v, w) n = n + 1 if v ~= w then bad[#bad + 1] = what .. " got " .. tostring(v) end end
local f = coop8_enemies_move_refused
is("just ended: wait", f(true, false, false, 10.0, 10.2), "wait")
is("still ended half a second on: afresh", f(true, false, false, 10.0, 10.6), "afresh")
is("it runs again (the same move, begun anew)", f(false, false, false, 10.0, 10.6), nil)
is("held in a grab: not touched", f(true, true, false, 10.0, 10.6), nil)
is("dead: not touched", f(true, false, true, 10.0, 10.6), nil)
is("nothing was ended", f(true, false, false, nil, 10.6), nil)
is("the clock went back: wait anew", f(true, false, false, 10.0, 3.0), nil)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
