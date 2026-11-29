-- dev only, read-only: for every object at spots CS_IDS, its spawn bookkeeping: the props spawn controller, the
-- spawn info that owns the object (name, completed / spawned), the PropsOrder spawner guid
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function nm(o)
    if o == nil then return "nil" end
    local td = o:get_type_definition():get_full_name()
    local g = safe(o.call, o, "get_GameObject")
    local n = g and safe(g.call, g, "get_Name")
    return td .. (n and ("<" .. n .. ">") or "")
end
local out = {}
for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")):get_elements()) do
    local go = c:call("get_GameObject")
    local p = go:call("get_Transform"):call("get_Position")
    local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z)
    for _, want in ipairs(CS_IDS) do
        if id == want then
            local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            local pc = go:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
            local ref = safe(pc.get_field, pc, "PropsReference")
            local sc = ref and safe(ref.call, ref, "get_propsSpawnController")
            local own = sc and safe(sc.call, sc, "get_ownerSpawnInfo")
            local view = sc and safe(sc.call, sc, "get_ownerSpwanInfoObjectView")
            local s = string.format("%x %s %s node=%s | ctrl=%s finishHandle=%s | owner=%s completed=%s spawned=%s | view=%s",
                go:get_address(), id, go:call("get_UpdateSelf") and "live" or "stale", tostring(safe(bt.call, bt, "getCurrentNodeName", 0)),
                sc and nm(sc) or "nil", tostring(sc and safe(sc.call, sc, "get_hasFinishHandle")),
                own and nm(own) or "nil", tostring(own and safe(own.call, own, "get_isCompleted")), tostring(own and safe(own.call, own, "get_isSpawned")),
                view and nm(view) or "nil")
            out[#out + 1] = s
        end
    end
end
return table.concat(out, "\n")
