-- dev only, read-only: what a crate looks like, by structure: for the LIVE object at each spot in CL_IDS, every object
-- under it (3 levels) with drawn / updated and its components' Enabled flags (meshes, physics), one line each
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function walk(go, depth, pre, out)
    local comps = {}
    for _, k in ipairs(go:call("get_Components"):get_elements()) do
        local tn = k:get_type_definition():get_full_name()
        if tn ~= "via.Transform" then
            local en = safe(k.call, k, "get_Enabled")
            comps[#comps + 1] = tn:gsub("^via%.", ""):gsub("^app%.", "") .. (en == false and "(off)" or "")
        end
    end
    out[#out + 1] = string.format("%s%s draw=%s upd=%s [%s]", pre, go:call("get_Name"), tostring(safe(go.call, go, "get_DrawSelf")),
        tostring(safe(go.call, go, "get_UpdateSelf")), table.concat(comps, " "))
    if depth <= 0 then return end
    local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
    local n = 0
    while ch and n < 30 do
        local g = ch:call("get_GameObject")
        walk(g, depth - 1, pre .. "  ", out)
        ch = safe(ch.call, ch, "get_Next")
        n = n + 1
    end
end
local out = {}
for _, want in ipairs(CL_IDS) do
    for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")):get_elements()) do
        local go = c:call("get_GameObject")
        local p = go:call("get_Transform"):call("get_Position")
        if string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == want and go:call("get_UpdateSelf") then
            local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            out[#out + 1] = "== " .. want .. " node=" .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
            walk(go, 3, "  ", out)
        end
    end
end
return table.concat(out, "\n")
