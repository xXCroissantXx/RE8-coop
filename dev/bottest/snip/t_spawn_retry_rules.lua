-- t_spawn_retry_rules.lua (dev test, pure): an enemy the friend's game brought out and ours couldn't (Rose's castle lets
-- only 4 mold creatures be out at once; bots 2026-12-22: asked 30 times, then "never came out here", and the friend went on
-- fighting one that never appeared in our game). Asked every 4 s for 30 tries, then every 10 s for as long as the friend's
-- game still sends its lines; without them it is given up.
--   coop8_enemies_retry_rule(n, since, seen_ago)   n tries so far, s since the last, s since the friend's last line (nil:
--   none) -> "wait" / "ask" / "stop"
local f = coop8_enemies_retry_rule
if not f then return "FAIL coop8_enemies_retry_rule missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
check("asked 3 s ago", f(0, 3, nil), "wait")
check("asked 4.1 s ago", f(0, 4.1, nil), "ask")
check("the 30th try", f(29, 4.1, nil), "ask")
check("30 tries, the friend's no longer sent", f(30, 4.1, nil), "stop")
check("30 tries, its last line 20 s old", f(30, 10.1, 20), "stop")
check("30 tries, still sent: not yet", f(30, 4.1, 0.1), "wait")
check("30 tries, still sent, 10 s on", f(30, 10.1, 0.1), "ask")
check("100 tries, still sent", f(100, 10.1, 0.1), "ask")
-- (the castle, bots 2026-12-22: em1600 came out in A for a moment and was taken away by the story; B went on asking for it, 9999 health)
check("their lines for it stopped 16 s ago", f(1, 4.1, 16), "stop")
check("their lines stopped 10 s ago: a scene, perhaps", f(1, 4.1, 10), "ask")
check("never seen there (not every kind sends lines)", f(5, 4.1, nil), "ask")
-- asked again while its spawn point was still bringing it out (em1600's own 3.5 s delay, a game running slowly), the game
-- threw the point back to waiting for a body, with the only one of its kind already in its hands: it never came out
check("4.1 s on, its spawn point still at it", f(0, 4.1, nil, true), "wait")
check("30 tries, still at it", f(30, 10.1, 0.1, true), "wait")
check("still at it after 30 s: stuck, asked again", f(3, 30.1, nil, true), "ask")
local st = sdk.find_type_definition("app.Spawn.SpawnStateName")
local function h(n) return st:get_field(n):get_data(nil) end
local b = coop8_enemies_spawn_busy
if not b then return "FAIL coop8_enemies_spawn_busy missing" end
for n, want in pairs({ NoneHash = false, SpawnHash = false, SpawnWaitHash = true, SpawnSetupHash = true, FinishWaitHash = true }) do
    check("busy in " .. n, b(h(n)), want)
end
-- (its delay runs in the state "Spawn", the one of waiting for a body too: bots 2026-12-22, asked again 4.2 s on)
check("its delay still running, 0.3 s left", b(h("SpawnHash"), 0.3), true)
check("its delay over", b(h("SpawnHash"), 0), false)
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
