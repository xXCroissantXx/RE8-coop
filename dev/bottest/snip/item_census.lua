-- item_census.lua (dev only, read-only): every item placement (app.Spawn.ItemSpawnInfo) with its state.
-- one line each: guid itemId stack spawned completed start end folder
local out = {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
for _, c in ipairs(B.find_all("app.Spawn.ItemSpawnInfo")) do
    local g = safe(function() return c:call("get_myGUID"):call("ToString") end) or "?"
    local id = safe(c.call, c, "get_spawnItemId")
    local n = safe(c.call, c, "get_spawnStackNum")
    local sp = safe(c.call, c, "get_isSpawned")
    local cp = safe(c.call, c, "get_isCompleted")
    local s, e = safe(c.get_field, c, "StartInteractNum"), safe(c.get_field, c, "EndInteractNum")
    local go = c:call("get_GameObject")
    local f = safe(function() return go:call("get_Folder"):call("get_Name") end) or "?"
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    out[#out + 1] = table.concat({ g, tostring(id), tostring(n), tostring(sp), tostring(cp), tostring(s), tostring(e), f,
        p and string.format("%.1f,%.1f,%.1f", p.x, p.y, p.z) or "?" }, " ")
end
table.sort(out)
return #out .. "\n" .. table.concat(out, "\n")
