-- t_shelf_world.lua (dev only): a friend's word about a shelf goes with the friend's world, if it wasn't put on ours yet (a restart from the checkpoint by both: the first one back
-- heard the other's old "pushed" and pushed the shelf again, for both)
local n, bad = 0, {}
local function ok(what, v) n = n + 1 if not v then bad[#bad + 1] = what end end
local G, id = coop8_gimmicks, "sm83_219_Shelf_00_MoveBreak@-990.0,1.0,1.0"
local function hear(l) for _, h in ipairs(coop8_event_handlers) do pcall(h, l, nil) end end
G.sh_know[id], G.sh_pending[id] = nil, nil
hear("gshelf " .. id .. " 1 3") ok("heard: waits for our shelf", G.sh_know[id] ~= nil and G.sh_pending[id] ~= nil)
coop8_world_forget.gimmicks("theirs") ok("their world went: gone, all of it", G.sh_know[id] == nil and G.sh_pending[id] == nil)
hear("gshelf " .. id .. " 1 3") G.sh_pending[id] = nil      -- (put on ours)
coop8_world_forget.gimmicks("theirs") ok("on ours already: it stays", G.sh_know[id] ~= nil and G.sh_know[id].pushed == true)
coop8_world_forget.gimmicks("mine") ok("our world went", G.sh_know[id] == nil)
-- told again with nothing known of the shelf yet (just loaded): never as a bare gsuccess, that would count as a new push
local say = {} for _, f in ipairs(coop8_resync_providers) do local k, r = pcall(f) for _, l in ipairs(k and type(r) == "table" and r or {}) do say[#say + 1] = tostring(l) end end
G.gs_state[id] = true local bare, first = false, nil
for _, f in ipairs(coop8_resync_providers) do local k, r = pcall(f) for _, l in ipairs(k and type(r) == "table" and r or {}) do l = tostring(l) if l:find(id, 1, true) then first = first or l end end end
G.gs_state[id] = nil
ok("an unknown shelf that is pushed: its move first (" .. tostring(first) .. ")", first == "gshelf " .. id .. " 1 0")
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
