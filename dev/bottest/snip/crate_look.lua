-- crate_look.lua (dev only, read-only): breakable crates near the player and the components on them.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local me = B.player():call("get_Transform"):call("get_Position")
local out, list = {}, {}
for _, c in ipairs(B.find_all("app.PropsBreakItemBoxParam")) do
    local go = c:call("get_GameObject")
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    if p then list[#list + 1] = { go = go, p = p, d = math.sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2) } end
end
table.sort(list, function(a, b) return a.d < b.d end)
out[#out + 1] = #list .. " crates"
for i, e in ipairs(list) do
    if i > (CL_N or 3) then break end
    local comps = {}
    for _, c in ipairs(e.go:call("get_Components"):get_elements()) do comps[#comps + 1] = c:get_type_definition():get_full_name() end
    out[#out + 1] = string.format("%s @%.1f,%.1f,%.1f d=%.1f draw=%s: %s", e.go:call("get_Name"), e.p.x, e.p.y, e.p.z, e.d,
        tostring(safe(e.go.call, e.go, "get_DrawSelf")), table.concat(comps, ", "))
    -- children
    local tr = e.go:call("get_Transform")
    local ch = safe(tr.call, tr, "get_Child")
    while ch do
        local cg = ch:call("get_GameObject")
        local cc = {}
        for _, c in ipairs(cg:call("get_Components"):get_elements()) do cc[#cc + 1] = c:get_type_definition():get_full_name() end
        out[#out + 1] = "   child " .. cg:call("get_Name") .. ": " .. table.concat(cc, ", ")
        ch = safe(ch.call, ch, "get_Next")
    end
end
return table.concat(out, "\n")
