-- t_kill_ash.lua (dev test, pure; playtest 2026-12-19: "the cellar enemies don't disintegrate for the person who didn't
-- kill them"). The host's log: em1250_Prison_A_03 killed here on the friend's word at 22:22:24.824 and made a copy (its
-- AI off) 0.05 s later, its death not yet read; A_02 killed while a copy. An enemy's own AI plays its death (the
-- castle's burn to ash): one being killed here is never made a copy, and a copy is given its AI back before the kill.
--   coop8_enemies_can_follow(e, now)       false for KILL_HOLD s after a kill here (e.kill_t / e.friend_kill_t)
--   coop8_enemies_kill_frees(is_copy)      true: a copy runs here again before the friend's kill is made
local f, g = coop8_enemies_can_follow, coop8_enemies_kill_frees
if not (f and g) then return "FAIL coop8_enemies_can_follow / coop8_enemies_kill_frees missing" end
local bad, out = 0, {}
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("settled, never killed", f({ t0 = 0 }, 100), true)
check("just came out", f({ t0 = 99.5 }, 100), false)
check("killed here 0.05 s ago (its death not read yet)", f({ t0 = 0, friend_kill_t = 99.95 }, 100), false)
check("our kill landing", f({ t0 = 0, kill_t = 99 }, 100), false)
check("killed here long ago", f({ t0 = 0, friend_kill_t = 50 }, 100), true)
check("a copy is freed before the kill", g(true), true)
check("ours is left as it is", g(false), false)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
