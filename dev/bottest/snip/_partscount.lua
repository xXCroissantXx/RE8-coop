-- dev only, read-only: per mesh under MP_ROOT ("player" / "ghost"): getPartsEnableCount, get_MaterialNum, and the
-- parts that are OFF within that count
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root
if MP_ROOT == "ghost" then root = coop8_ghost_body and coop8_ghost_body()
else local pm = sdk.get_managed_singleton("app.PropsManager") root = pm and pm:get_field("<Player>k__BackingField") end
if not root then return "no " .. tostring(MP_ROOT) end
local out = {}
local function visit(go, depth)
    if depth > 3 then return end
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local p = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
    if p then
        local n = safe(m.call, m, "getPartsEnableCount") or -1
        local off = {}
        for i = 0, n - 1 do if safe(m.call, m, "getPartsEnable", i) == false then off[#off + 1] = tostring(i) end end
        out[#out + 1] = string.format("%s parts=%d materials=%s off={%s}", p:match("([^/]+)%.mesh$") or p, n, tostring(safe(m.call, m, "get_MaterialNum")), table.concat(off, ","))
    end
    local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
    while ch do
        local cg = safe(ch.call, ch, "get_GameObject")
        if cg then visit(cg, depth + 1) end
        ch = safe(ch.call, ch, "get_Next")
    end
end
visit(root, 0)
table.sort(out)
return table.concat(out, "\n")
