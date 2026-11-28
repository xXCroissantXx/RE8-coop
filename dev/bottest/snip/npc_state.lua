local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
for _, c in ipairs(B.find_all("app.Spawn.EnemySpawnInfo")) do
    local go = c:call("get_GameObject")
    local n = go:call("get_Name")
    if n:find("em410[345]") then
        local inst = safe(c.call, c, "get_spawnInstance")
        local p = inst and inst:call("get_Transform"):call("get_Position")
        out[#out + 1] = string.format("%s spawned=%s done=%s sleep=%s state=%s inst=%s draw=%s update=%s pos=%s", n, tostring(c:call("get_isSpawned")), tostring(c:call("get_isCompleted")),
            tostring(c:call("get_isSleep")), tostring(c:call("get_currentStateHash")), tostring(inst ~= nil), tostring(inst and inst:call("get_DrawSelf")), tostring(inst and inst:call("get_UpdateSelf")),
            p and string.format("%.1f %.1f %.1f", p.x, p.y, p.z) or "-")
    end
end
table.sort(out)
return table.concat(out, "\n")
