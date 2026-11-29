-- t_edone_event.lua (dev test): a cutscene's own actors (spawn points "..._EV_<n>") are never shared as finished
-- (playtest 2026-11-29: the host's game finished c02_1_Barn_Event_03/em1240_EV_00 at the end of its scene; the
-- friend, behind, then played the hand-bite scene c21e131 and its lycan was removed the moment it came out).
if not coop8_enemies_scene_actor then return "FAIL coop8_enemies_scene_actor missing" end
local out, bad = {}, 0
local function check(id, want)
    local got = coop8_enemies_scene_actor(id)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s scene_actor(%s) = %s (want %s)", got == want and "PASS" or "FAIL", id, tostring(got), tostring(want))
end
check("c02_1_Barn_Event_03/em1240_EV_00", true)
check("c02_1_Barn_Event_03/em1240_EV_01", true)
check("c02_1_Barn_Event_01/em1240_SpawnInfo_Event_00", false)   -- a real fight in the barn
check("c02_1_NpcSet_06/em1110_SpawnInfo_NpcSet_06", false)
local E = coop8_enemies
local id = "c02_1_Barn_Event_03/em1240_EV_00"
E.pending_done[id], E.friend_done[id] = nil, nil
for _, h in ipairs(coop8_event_handlers) do pcall(h, "edone " .. id) end
local ignored = E.pending_done[id] == nil and not E.friend_done[id]
if not ignored then bad = bad + 1 end
out[#out + 1] = (ignored and "PASS" or "FAIL") .. " a friend's 'edone' for a scene actor is ignored here"
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
