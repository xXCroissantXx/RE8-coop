-- t_revive_rules.lua (dev test, audit 2026-12-18): who can get whom up.
--   B6 a friend in another chapter (or a joiner behind / ahead) can't reach us: we don't go down waiting 90 s for them.
--   B4 a friend who died for real (the game's own death, while we were down) told us so, and their body can't get us up.
--   B5 a scene while down holds the 90 s and doesn't pull us back to where we fell.
--   B7 a joiner's down / up / gameover reach the host (they carry no world state).
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (got == want and "" or " (wanted " .. tostring(want) .. ")")
end
local can, tell, hold = coop8_revive_friend_can_come, coop8_revive_tell_death, coop8_revive_down_hold
if not (can and tell and hold) then return "FAIL coop8_revive_friend_can_come / tell_death / down_hold missing" end
-- can(sample here, friend down, s since the friend's real death, friend's chapter, ours, joiner apart)
check("here, same chapter", can(true, false, 1000, "Chapter2_1", "Chapter2_1", false), true)
check("here, chapters unknown", can(true, false, 1000, nil, nil, false), true)
check("here, ours unknown (a scene between chapters)", can(true, false, 1000, "Chapter3_1", nil, false), true)
check("no sample", can(false, false, 1000, "Chapter2_1", "Chapter2_1", false), false)
check("friend down", can(true, true, 1000, "Chapter2_1", "Chapter2_1", false), false)
check("friend died 5 s ago", can(true, false, 5, "Chapter2_1", "Chapter2_1", false), false)
check("friend in another chapter", can(true, false, 1000, "Chapter2_3", "Chapter2_6", false), false)
check("a joiner behind / ahead", can(true, false, 1000, nil, nil, true), false)
-- tell(our player dead, already told, the mod's own real death under way, down)
check("dead by the game, not told", tell(true, false, false, false), "tell")
check("dead, told", tell(true, true, false, false), nil)
check("dead by the mod (die_for_real sent it)", tell(true, false, true, false), nil)
check("alive again after telling", tell(false, true, false, false), "rearm")
check("alive", tell(false, false, false, false), nil)
-- give_up(s down, s since the friend's game was last heard)
local give = coop8_revive_give_up
check("down 20 s, the friend here", give and give(20, 0), nil)
check("down 20 s, the friend loading for 25 s", give and give(20, 25), nil)
check("down 45 s, the friend gone for 41", give and give(45, 41) ~= nil, true)
check("down 91 s, the friend here", give and give(91, 0) ~= nil, true)
-- hold(a scene runs, in play)
check("down, playing", hold(false, true), false)
check("down, a scene", hold(true, false), true)
check("down, loading", hold(false, false), true)
-- the join filter
local J = coop8_join_state
if not (J and coop8_join_allows) then check("coop8_join_state / allows", nil, "present") else
    local role, gen = J.role, coop8_join_gen
    J.role = "joiner"
    check("joiner sends down", coop8_join_allows("down"), true)
    check("joiner sends up", coop8_join_allows("up"), true)
    check("joiner sends gameover", coop8_join_allows("gameover"), true)
    check("joiner still holds a story step", coop8_join_allows("story c02_1_Main 100"), false)
    check("joiner still holds 'downstairs'", coop8_join_allows("downstairs"), false)
    J.role = role
end
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. (bad > 0 and ("\n" .. table.concat(out, "\n")) or "")
