-- t_shelf_scene.lua (dev only; ruletest.py gimmicks): a scene that takes our player out of play is no new world: the shelf stays known. Forgotten, a push within 6 s after such a
-- scene slid back by itself, and the friend never heard of it (review 2026-12-30)
if not RT_FRAMES then return "PASS skipped (only without a game)" end
local G, id, was = coop8_gimmicks, "sm83_219_Shelf_00_MoveBreak@-992.0,1.0,1.0", coop8_in_play
G.sh_there[id], G.sh_state[id], G.sh_know[id] = 1, false, { n = 0, pushed = false }
coop8_in_play = function() return false end for _, f in ipairs(RT_FRAMES) do pcall(f) end
local kept = G.sh_there[id] == 1 and G.sh_state[id] == false
coop8_world_gone_listeners.gimmicks("retry") local gone = G.sh_there[id] == nil and G.sh_state[id] == nil and G.sh_know[id] == nil
coop8_in_play = was
return kept and gone and "PASS 2 checks" or "FAIL kept over a scene: " .. tostring(kept) .. ", gone with the world: " .. tostring(gone)
