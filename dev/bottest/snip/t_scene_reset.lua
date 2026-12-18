-- t_scene_reset.lua (dev test, audit 2026-12-18, B10): the scenes this game played are forgotten when our world goes
-- back (a Restart, a load, a new game): after a Restart to before a scene, the friend's playing of it was refused here
-- ("played here already") for the whole run.
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (got == want and "" or " (wanted " .. tostring(want) .. ")")
end
local L, P = coop8_world_jump_listeners, coop8_scenes_played_here
if not (L and L.story and P) then return "FAIL coop8_world_jump_listeners.story missing" end
local keep = {}
for k, v in pairs(P) do keep[k] = v end
P["c21e000_test"] = os.clock()
L.story("retry")
check("forgotten after our Restart", P["c21e000_test"], nil)
P["c21e000_test"] = os.clock()
L.story("load")
check("forgotten after our load", P["c21e000_test"], nil)
for k, v in pairs(keep) do P[k] = v end
-- the jump hook's callback tells every listener
local E = coop8_enemies
local heard, real = nil, L.story
L.story = function(kind) heard = kind end
local jump = E.jump
pcall(coop8_enemies_on_jump, "retry")
E.jump = jump
L.story = real
check("coop8_enemies_on_jump tells the listeners", heard, "retry")
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. (bad > 0 and ("\n" .. table.concat(out, "\n")) or "")
