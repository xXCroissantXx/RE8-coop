-- t_enemy_gates.lua (dev test, audit 2026-12-18): when the friend's word may change an enemy here.
--   1. Bringing out an enemy (requestSpawn) only in a settled game and never two within SPAWN_GAP s: bot B crashed 2.5 s
--      after 10 came out in one frame while a chapter loaded (2026-11-28). The friend's waiting spawns kept to that; the
--      asking-again (every 4 s, all of a burst at the same moment, settled or not) and a "espawn" arriving in a settled game
--      (a re-sync sends many at once) didn't.
--   2. A kill or a hit goes through the game's own damage from OUR player: with no player out (a load, a scene that parks
--      it) it was asked with no attacker at all; it waits (E.pending_kill) till we're in play.
--   3. A "finished" from the friend waits for a settled game with no scene running, also when the enemy is already out here
--      (only the ones not out yet did: coop8_enemies_pending_done_action).
local E = coop8_enemies
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (got == want and "" or " (wanted " .. tostring(want) .. ")")
end
local s, k, d = coop8_enemies_spawn_now, coop8_enemies_kill_now, coop8_enemies_done_now
if not (s and k and d) then return "FAIL coop8_enemies_spawn_now / kill_now / done_now missing" end
check("spawn: settled, none brought out yet", s(true, nil, 100), true)
check("spawn: settled, one 0.05 s ago", s(true, 99.95, 100), false)
check("spawn: settled, one 0.3 s ago", s(true, 99.7, 100), true)
check("spawn: not settled", s(false, nil, 100), false)
check("spawn: not settled, long since the last", s(false, 10, 100), false)
check("spawn: the clock went back", s(true, 200, 100), true)
check("kill: in play, our player out", k(true, true), true)
check("kill: loading", k(false, true), false)
check("kill: no player", k(true, false), false)
check("kill: neither", k(false, false), false)
check("finished: settled, no scene", d(true, false, false), "apply")
check("finished: a scene runs", d(true, true, false), "wait")
check("finished: not settled", d(false, false, false), "wait")
check("finished: it came out in a scene here", d(true, false, true), "drop")
-- the kill itself, on a made-up enemy: nothing is asked of it while we aren't in play, and the kill is kept
if not E.kill_here then check("E.kill_here (for this test)", nil, "a function") else
    local calls = {}
    local dc = { call = function(_, m) calls[#calls + 1] = m if m == "get_isDead" then return false end if m == "get_health" then return 50.0 end return nil end }
    local play_f, was = coop8_in_play, E.pending_kill["__gate_test"]
    coop8_in_play = function() return false end
    local ok, r = pcall(E.kill_here, { id = "__gate_test", dc = dc }, "test")
    coop8_in_play = play_f
    check("kill while not in play: no error", ok, true)
    check("  not applied", r, false)
    local hit = false
    for _, m in ipairs(calls) do if m:find("addManualDamage", 1, true) or m:find("setHealth", 1, true) then hit = true end end
    check("  the enemy wasn't touched", hit, false)
    check("  kept for later", E.pending_kill["__gate_test"], true)
    E.pending_kill["__gate_test"] = was
end
-- 4. (B8) our own load or new game with no friend here: the old friend's marks (kills / finishes / spawns waiting for
--    enemies not out here) are of their world, not the one we load: forgotten. With the friend here, or a Restart, kept.
local fm = coop8_enemies_forget_friend_marks
if not fm then check("coop8_enemies_forget_friend_marks", nil, "a function") else
    check("forget: our load, alone", fm("load", false), true)
    check("forget: new game, alone", fm("new", false), true)
    check("forget: our load, friend here", fm("load", true), false)
    check("forget: our Restart, alone", fm("retry", false), false)
end
if E.forget_friend_marks then
    local keep = {}
    for _, k in ipairs({ "pending_kill", "pending_done", "friend_done", "pending_spawn", "spawn_retry" }) do keep[k] = E[k] E[k] = { x = true } end
    E.forget_friend_marks("test")
    local left = 0
    for k in pairs(keep) do if next(E[k]) ~= nil then left = left + 1 end end
    check("forget: every mark table emptied", left, 0)
    for k, v in pairs(keep) do E[k] = v end
else check("E.forget_friend_marks", nil, "a function") end
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. (bad > 0 and ("\n" .. table.concat(out, "\n")) or "")
