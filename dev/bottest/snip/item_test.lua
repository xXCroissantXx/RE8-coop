-- item_test.lua (dev only): IT.mode = "list" | "kill" | "pick"; IT.idx = which spawned placement.
-- kill: the placement's requestKill(nil) (what the friend's pickup would do here); pick: SetForceInteract(player).
IT = IT or { mode = "list", idx = 1 }
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local function id_of(c)
    local go = c:call("get_GameObject")
    local f = safe(function() return go:call("get_Folder"):call("get_Name") end) or "?"
    return f .. "/" .. go:call("get_Name")
end
local function st(c)
    local inst = safe(c.call, c, "get_spawnInstance")
    local ip = inst and safe(function() return inst:call("get_Transform"):call("get_Position") end)
    return string.format("item=%s n=%s spawned=%s completed=%s used=%s start=%s end=%s inst=%s %s draw=%s", tostring(safe(c.call, c, "get_spawnItemId")),
        tostring(safe(c.call, c, "get_spawnStackNum")), tostring(safe(c.call, c, "get_isSpawned")), tostring(safe(c.call, c, "get_isCompleted")),
        tostring(safe(c.call, c, "get_isUsed")), tostring(safe(c.call, c, "GetStartInteractNum")), tostring(safe(c.call, c, "GetEndInteractNum")),
        inst and inst:call("get_Name") or "-", ip and string.format("%.1f,%.1f,%.1f", ip.x, ip.y, ip.z) or "",
        tostring(inst and safe(inst.call, inst, "get_DrawSelf")))
end
local sp = {}
for _, c in ipairs(B.find_all("app.Spawn.ItemSpawnInfo")) do
    if safe(c.call, c, "get_isSpawned") == true and safe(c.call, c, "get_isCompleted") ~= true then sp[#sp + 1] = c end
end
table.sort(sp, function(a, b) return id_of(a) < id_of(b) end)
local o = {}
if IT.mode == "list" then
    for i, c in ipairs(sp) do o[#o + 1] = i .. " " .. id_of(c) .. " " .. st(c) end
    return table.concat(o, "\n")
end
local c = IT.target and nil
for _, x in ipairs(B.find_all("app.Spawn.ItemSpawnInfo")) do if IT.target and id_of(x) == IT.target then c = x end end
c = c or sp[IT.idx]
if not c then return "none" end
IT.target = id_of(c)
o[#o + 1] = "before " .. IT.target .. " " .. st(c)
if IT.mode == "kill" then o[#o + 1] = "requestKill " .. tostring(pcall(c.call, c, "requestKill", nil))
elseif IT.mode == "pick" then o[#o + 1] = "force " .. tostring(pcall(c.call, c, "SetForceInteract", B.player()))
elseif IT.mode == "finish" then o[#o + 1] = "completedFinish " .. tostring(pcall(c.call, c, "completedFinish"))
elseif IT.mode == "look" then end
o[#o + 1] = "after " .. st(c)
return table.concat(o, "\n")
