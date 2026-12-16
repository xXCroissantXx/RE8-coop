-- t_enemy_kill_lands.lua (dev test, pure): the friend's kill on an enemy a plain hit can't hurt (Heisenberg, 2026-12-15) is made with
-- its health half a second later; one our own game runs and forbids to die is left.
--   coop8_enemies_kill_step(kill_t, now, dead, copy, held)   "none", "wait", "done" or "health"
local f = coop8_enemies_kill_step
if not f then return "FAIL coop8_enemies_kill_step missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("no kill sent", f(nil, 100, false, true, false), "none")
check("just hit, not landed yet", f(99.9, 100, false, true, false), "wait")
check("landed", f(99.9, 100, true, true, false), "done")
check("a copy, half a second on and alive", f(99.4, 100, false, true, false), "health")
check("ours, not held", f(99.4, 100, false, false, false), "health")
check("ours, held alive by the game", f(99.4, 100, false, false, true), "done")
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
