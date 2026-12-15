-- t_enemy_down.lua (dev test, pure): while one player is down, the standing player's game runs the enemies, whoever is
-- nearer and whoever hurt them last; both standing or both down, the usual rules.
--   coop8_enemies_down_rule(we_down, friend_down)   "take" (we run them), "follow" (the friend does) or nil
local rule = coop8_enemies_down_rule
if not rule then return "FAIL coop8_enemies_down_rule missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("both standing", rule(false, false), nil)
check("friend down", rule(false, true), "take")
check("we are down", rule(true, false), "follow")
check("both down", rule(true, true), nil)
-- the friend's word ("edown 1" / "edown 0") as the event handler keeps it, and how long it holds without another
local said = coop8_enemies_friend_down
if not said then return "FAIL coop8_enemies_friend_down missing" end
check("never said", said(nil, 100), false)
check("said 5 s ago", said(95, 100), true)
check("said 101 s ago (a lost 'up')", said(-1, 100), false)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
