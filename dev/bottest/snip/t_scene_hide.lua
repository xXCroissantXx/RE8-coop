-- t_scene_hide.lua (dev test, pure): the friend's body is hidden while a cutscene runs here OR in the friend's game
-- (sample flag 8, sent while their game plays a cutscene; owner's wish 2026-11-29: the body never stands in a scene).
local f = coop8_ghost_hide_for_scene
if not f then return "FAIL coop8_ghost_hide_for_scene missing" end
local out, bad = {}, 0
local function check(what, flags, here, want)
    local got = f(flags, here)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
check("no scene anywhere", 4, false, false)
check("scene here", 4, true, true)
check("scene in the friend's game", 4 | 8, false, true)
check("crouched friend in a scene", 4 | 8 | 1, false, true)
check("no flags yet", nil, false, false)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
