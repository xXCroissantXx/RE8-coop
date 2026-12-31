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
-- reach(we are down in a mech)
local reach = coop8_revive_reach
check("on foot", reach and reach(false), 2.8)
check("in a mech", reach and reach(true), 9.0)
-- kill_again(dead, since the last blow): a mech stays on 1 at its first fatal hit
local again = coop8_revive_kill_again or function() return "missing" end
check("just hit", again(false, 0.5), false)
check("still up a second on", again(false, 1.1), true)
check("destroyed", again(true, 5.0), false)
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
do      -- Rose's last boss: her last attack not answered in time (she never offers it again; bots 2026-12-23)
    local f = coop8_revive_final or function() return "missing" end
    check("no finale: down as ever", f(nil, false, false), nil)
    check("in the finale, hurt by something else: down as ever", f("ours", false, false), nil)
    check("missed here: a real game over", f("ours", true, false), "die")
    check("missed there: ours too", f("theirs", false, true), "die")
    check("the friend's death outside the finale: not ours", f(nil, false, true), nil)
end
do      -- a real death the game doesn't let happen (Rose's last boss: her player stays at 1; bots 2026-12-23)
    local f = coop8_revive_ask_over or function() return "missing" end
    check("just hit: wait", f(false, 1.0, false), false)
    check("dead: nothing to ask", f(true, 5.0, false), false)
    check("still alive: the game over is asked for", f(false, 3.1, false), true)
    check("once", f(false, 4.0, true), false)
    -- (review 2026-12-24: the blow and the game over are for the body that was to die, not for the one after the Restart)
    local g = coop8_revive_death_over or function() return "missing" end
    check("still the same body, alive: goes on", g(false, 7, 7), false)
    check("dead: done", g(true, 7, 7), true)
    check("no body (loading): done", g(false, nil, 7), true)
    check("another body (after a Restart): done", g(false, 8, 7), true)
end
do      -- re-armed after a real death that didn't come, but not under the game over screen (review 2026-12-24: in Rose's last fight she isn't dead on it)
    local f = coop8_revive_rearm or function() return "missing" end
    check("just now: no", f(false, 5, false, true), false)
    check("alive after all", f(false, 11, false, true), true)
    check("the game over screen is up", f(false, 60, true, true), false)
    check("another body (Restart), the flag left on", f(false, 60, true, false), true)
    check("dead", f(true, 60, false, true), false)
end
do      -- 3-4 players (review 2026-12-24): only the death of the one whose finale it is ends it for those watching
    local f = coop8_revive_final_told or function() return "missing" end
    check("the finale's owner died", f(2, 2), true)
    check("another friend died", f(3, 2), false)
    check("two players: the friend has no number", f(nil, 1), true)
    check("no finale of a friend's", f(1, nil), false)
end
-- a killing grab that drags its victim into the floor (Rose's mannequins: 2.4 m under it, bots 2026-12-30): down where they last stood
do
    local f = coop8_revive_sunk
    if not f then return "FAIL coop8_revive_sunk missing" end
    local st = { x = -286.0, y = -24.4, z = 9.6 }
    local function is(x, y, z, stand) return f({ x = x, y = y, z = z }, stand) ~= nil end
    check("2.4 m under the floor", is(-286.0, -26.8, 9.6, st), true)
    check("where it stood is given back", f({ x = -286.0, y = -26.8, z = 9.6 }, st), st)
    check("on the floor", is(-285.5, -24.4, 9.9, st), false)
    check("a step lower", is(-285.5, -24.8, 9.9, st), false)
    check("higher up", is(-286.0, -22.0, 9.6, st), false)
    check("thrown somewhere else, far off", is(-280.0, -27.0, 9.6, st), false)
    check("never stood anywhere yet", is(-286.0, -26.8, 9.6, nil), false)
    local k = coop8_enemies_sinks
    if not k then return "FAIL coop8_enemies_sinks missing" end
    local b = coop8_enemies_back_to
    if not b then return "FAIL coop8_enemies_back_to missing" end
    local far, near, there = { x = -292.0, y = -24.4, z = 12.9 }, { x = -286.5, y = -24.4, z = 14.2 }, { x = -285.4, y = -24.4, z = 10.0 }
    local down = { x = -285.4, y = -26.7, z = 10.0 }
    check("dragged one down: back to where it was 4 m off", b({ far, near, there }, down), near)
    check("the places on its way down don't count", b({ far, near, there, { x = -285.4, y = -25.6, z = 10.0 } }, down), near)
    check("never that far off: where it began", b({ there }, down), there)
    -- a copy: drawn up again on the friend's word already, its body still below (t: s it was there)
    local up = { x = -285.3, y = -24.4, z = 12.2, t = 10.3 }
    local d1 = { x = -285.4, y = -26.7, z = 10.0, t = 9.9 }
    check("just drawn up: still dragged down", b({ far, near, there, d1, up }, up, 10.4), near)
    check("long ago: over", b({ far, near, there, d1, up }, up, 14), nil)
    check("still on the floor: nothing", b({ far, near, there }, there), nil)
    check("nothing known", b({}, down), nil)
    -- (review 2026-12-30: down a staircase it had come, the top of it counted as the floor it was under)
    local st = {} for i = 0, 12 do st[#st + 1] = { x = i * 0.5, y = -0.3 * i, z = 0, t = 20 + i * 0.3 } end
    check("came down a staircase: nothing", b(st, { x = 6, y = -3.6, z = 0 }), nil)
    check("... nor for a copy", b(st, { x = 6, y = -3.6, z = 0 }, 23.7), nil)
    check("dragged down at the foot of it: up again", b(st, { x = 6, y = -5.9, z = 0.5 }) ~= nil, true)
    check("a mannequin comes up again", k("c10_2_2_EnemySet_01/em1401_SpawnInfo#6"), true)
    check("Rose's faceless ones too", k("x/em1500_SpawnInfo_02#2"), true)
    check("a lycan that jumped off a roof stays down", k("x/em1240_SpawnInfo"), false)
end
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. (bad > 0 and ("\n" .. table.concat(out, "\n")) or "")
