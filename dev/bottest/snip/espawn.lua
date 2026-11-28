local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local list = B.find_all("app.Spawn.EnemySpawnInfo")
out[#out + 1] = #list .. " enemy spawn infos"
for _, c in ipairs(list) do
    local go = c:call("get_GameObject")
    local inst = safe(c.call, c, "get_spawnInstance")
    local g = safe(c.call, c, "get_myGUID")
    local f = safe(go.call, go, "get_Folder")
    local p = inst and safe(function() return inst:call("get_Transform"):call("get_Position") end)
    out[#out + 1] = string.format("%s\t%s\tspawned=%s done=%s used=%s sleep=%s alias=%s\tinst=%s %s\t%s", tostring(go:call("get_Name")), tostring(g and safe(g.call, g, "ToString")),
        tostring(safe(c.call, c, "get_isSpawned")), tostring(safe(c.call, c, "get_isCompleted")), tostring(safe(c.call, c, "get_isUsed")), tostring(safe(c.call, c, "get_isSleep")),
        tostring(safe(c.call, c, "get_alias")), tostring(inst and inst:call("get_Name")), p and string.format("(%.1f %.1f %.1f)", p.x, p.y, p.z) or "",
        tostring(f and f:call("get_Path")):gsub(".*ChapterTPS/", ""))
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
