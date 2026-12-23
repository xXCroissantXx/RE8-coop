-- t_spawn_busy_ask.lua (dev test): the friend's "it came out" for a spawn point this game is bringing out itself. Asked again
-- then, the game dropped the body it already had, and the pool never gave it out any more (Rose's castle, em1600, bots
-- 2026-12-22: 3.5 s of delay in both games, A's message as B's ended). Fake spawn points: nothing in the game is touched.
local E = coop8_enemies
if not E.spawn_here then return "FAIL coop8_enemies.spawn_here missing" end
local st = sdk.find_type_definition("app.Spawn.SpawnStateName")
local out, bad = {}, 0
for name, want in pairs({ NoneHash = 1, SpawnHash = 1, SpawnWaitHash = 0, SpawnSetupHash = 0, FinishWaitHash = 0 }) do
    local asked, id = 0, "t_busy/em1500_SpawnInfo_" .. name
    local info = { get_field = function(_, f) if f == "CurrentStateHash" then return st:get_field(name):get_data(nil) end end }
    info.call = function(_, m) if m == "requestSpawn" then asked = asked + 1 end if m == "get_isSpawned" or m == "get_isCompleted" then return false end end
    local t = E.spawn_t
    local ok, err = pcall(E.spawn_here, id, { info = info }, "dev test")
    local kept = E.spawn_retry[id] ~= nil
    E.spawn_retry[id], E.spawn_applying[id], E.appear[id], E.spawn_t = nil, nil, nil, t
    local good = ok and asked == want and kept
    if not good then bad = bad + 1 end
    out[#out + 1] = string.format("%s in %s: asked %d (want %d), looked at again later: %s %s", good and "PASS" or "FAIL", name, asked, want, tostring(kept), ok and "" or tostring(err))
end
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
