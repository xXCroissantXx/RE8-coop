-- dev only, read-only: every placed crate object grouped by name@position: live / stale counts and nodes
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local g, order = {}, {}
for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")):get_elements()) do
    local go = c:call("get_GameObject")
    local p = go:call("get_Transform"):call("get_Position")
    if math.abs(p.x) + math.abs(p.y) + math.abs(p.z) > 0.01 then
        local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z)
        local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        if not g[id] then g[id] = {} order[#order + 1] = id end
        g[id][#g[id] + 1] = (go:call("get_UpdateSelf") and "L:" or "s:") .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
    end
end
local o = {}
for _, id in ipairs(order) do o[#o + 1] = id .. " " .. table.concat(g[id], ",") end
return table.concat(o, "\n")
