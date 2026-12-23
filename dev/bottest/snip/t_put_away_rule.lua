-- t_put_away_rule.lua (dev test, pure): an enemy put away here (its point says "out" and holds no body: the game does that when our
-- player leaves the place) while the friend's game still runs it. Back at the friend's side nothing brought it out again: the
-- friend fought four mold creatures our game didn't show (Rose's chapter 10_1, bots 2026-12-22).
--   coop8_enemies_back_rule(st)   st = { away = s it has been put away with the friend's lines coming, d = m from theirs to our
--   player, asked = s since we last asked for it (nil: never) } -> is it asked for now
local f = coop8_enemies_back_rule
if not f then return "FAIL coop8_enemies_back_rule missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
check("5 m off, for 3 s", f({ away = 3, d = 5 }), true)
check("only just put away (its body may be on its way)", f({ away = 0.5, d = 5 }), false)
check("we are far from it: the game put it away for that", f({ away = 60, d = 80 }), false)
check("asked 2 s ago", f({ away = 5, d = 5, asked = 2 }), false)
check("asked 6 s ago, still nothing", f({ away = 9, d = 5, asked = 6 }), true)
check("no place known", f({ away = 9 }), false)
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
