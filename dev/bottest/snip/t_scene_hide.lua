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
-- a scene that can't be skipped hides them too once it has our player (the truck, the handcuff machine; owner 2026-12-23: "hidden no matter
-- what during cutscenes"), not one that leaves our player free (the Duke talking)
local h = coop8_story_scene_hides
if not h then return "FAIL coop8_story_scene_hides missing" end
for _, c in ipairs({ { true, true, false, true }, { true, false, true, true }, { true, false, false, false }, { false, true, true, false }, { false, false, true, false } }) do
    if h(c[1], c[2], c[3]) ~= c[4] then return "FAIL running " .. tostring(c[1]) .. " skippable " .. tostring(c[2]) .. " has our player " .. tostring(c[3]) end
end
-- ... and the real one, in a scene that can be skipped (2026-12-24: it threw there, every frame, and the body stayed in the shot)
do
    local was = coop8_event_running
    coop8_event_running = function() return true end
    local ok, v = pcall(coop8_scene_ours, os.clock())
    coop8_event_running = was
    -- (in a game with no scene running it says "can't be skipped": then only that it answers)
    local es = sdk.get_managed_singleton("app.EventSystemApp")
    local noskip = es ~= nil and es:call("isNoSkipEvent()") == true
    if not ok or type(v) ~= "boolean" or not noskip and v ~= true then bad = bad + 1 out[#out + 1] = "FAIL the real one, in a scene: " .. tostring(v) end
end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
