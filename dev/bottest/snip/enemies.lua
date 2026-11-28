local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
for _, c in ipairs(B.find_all("app.EnemyUpdater")) do
    local go = c:call("get_GameObject")
    if safe(go.call, go, "get_DrawSelf") and safe(go.call, go, "get_UpdateSelf") then
        local p = go:call("get_Transform"):call("get_Position")
        local f = safe(go.call, go, "get_Folder")
        local comps = {}
        for _, k in ipairs(go:call("get_Components"):get_elements()) do local tn = k:get_type_definition():get_full_name() if tn:find("^app%.") then comps[#comps + 1] = (tn:gsub("^app%.", "")) end end
        out[#out + 1] = string.format("%s (%.1f %.1f %.1f) folder=%s\n   %s", go:call("get_Name"), p.x, p.y, p.z, tostring(f and f:call("get_Path")):gsub(".*ChapterTPS/", ""), table.concat(comps, ","))
    end
end
return #out .. " awake\n" .. table.concat(out, "\n")
