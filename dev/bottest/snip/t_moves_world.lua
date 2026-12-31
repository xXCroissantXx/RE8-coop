-- t_moves_world.lua (dev only): what goes both ways (the barricade shelf) or is counted (Chris's tank) starts afresh with a world that really goes: a Restart, a load, a new game. Kept
-- over a Restart, the shelf pushed itself before the door again, and a fresh tank had two strikes (review 2026-12-30)
local n, bad = 0, {}
local function ok(what, v) n = n + 1 if not v then bad[#bad + 1] = what end end
local G, id, tank = coop8_gimmicks, "sm83_219_Shelf_00_MoveBreak@-991.0,1.0,1.0", "sm84_168_Tank_00_Break@-991.0,1.0,1.0"
local function hear(l, from) for _, h in ipairs(coop8_event_handlers) do pcall(h, l, from) end end
local function put()
    G.sh_know[id], G.sh_state[id], G.sh_there[id], G.sh_applied[id], G.sh_pending[id] = { n = 2, pushed = true }, true, 1, 1, { t = 1, pushed = true }
    G.tank_known[tank], G.prog_pending[tank], G.gb_pending[tank], G.gb_state[tank], G.prog_pending["other"], G.gb_pending["other"] = 2, { t = 1, n = 2 }, 1, true, { t = 1, n = 1 }, 1
end
local gone = coop8_world_gone_listeners and coop8_world_gone_listeners.gimmicks
if not gone then return "FAIL coop8_world_gone_listeners.gimmicks missing" end
for _, kind in ipairs({ "retry", "load", "new" }) do
    put() gone(kind)
    for _, k in ipairs({ "sh_know", "sh_state", "sh_there", "sh_applied", "sh_pending" }) do ok(kind .. ": the shelf's " .. k, G[k][id] == nil) end
    ok(kind .. ": the tank's strikes", G.tank_known[tank] == nil and G.prog_pending[tank] == nil) ok(kind .. ": the tank broken", G.gb_pending[tank] == nil and G.gb_state[tank] == nil)
    ok(kind .. ": what isn't of these stays", G.prog_pending["other"] ~= nil and G.gb_pending["other"] ~= nil)
end
G.prog_pending["other"], G.gb_pending["other"] = nil, nil
-- a friend's world goes: what they said of theirs and isn't on ours yet; not what another friend said
for _, w in ipairs({ "retry", "load", "new" }) do
    gone("retry") hear("gshelf " .. id .. " 1 3", 2) hear("prog " .. tank .. " 2", 2) ok(w .. ": heard", G.sh_pending[id] ~= nil and G.prog_pending[tank] ~= nil)
    hear("eworld " .. w, 3) ok(w .. ", another one's: kept", G.sh_pending[id] ~= nil and G.prog_pending[tank] ~= nil)
    hear("eworld " .. w, 2) ok(w .. ", theirs: gone", G.sh_pending[id] == nil and G.sh_know[id] == nil and G.prog_pending[tank] == nil)
end
gone("retry")
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
