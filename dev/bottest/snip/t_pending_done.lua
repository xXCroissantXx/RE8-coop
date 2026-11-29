-- t_pending_done.lua (dev test, pure): what a remembered "finished" from the friend's game does with an enemy here.
-- An enemy that came out during a scene here is that scene's actor: the remembered "finished" is dropped (playtest
-- 2026-11-29: the hand-bite scene's lycan and the church scene's big em1060 were missing in the game behind).
local f = coop8_enemies_pending_done_action
if not f then return "FAIL coop8_enemies_pending_done_action missing" end
local out, bad = {}, 0
local function check(what, settled, scene_now, out_in_scene, want)
    local got = f(settled, scene_now, out_in_scene)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), want)
end
check("in play, came out in play", true, false, false, "apply")
check("loading", false, false, false, "wait")
check("a scene runs now", true, true, false, "wait")
check("came out during a scene", true, false, true, "drop")
check("came out during a scene, scene still on", true, true, true, "drop")
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
