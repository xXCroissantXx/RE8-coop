-- dev only: break the physics box of the live crate at PB_ID the way PB_HOW says ("outside" = setBreakImmediateFromOutSide,
-- "start" = startBreak(box position)); returns the box's IsBroken before
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")):get_elements()) do
    local go = c:call("get_GameObject")
    local p = go:call("get_Transform"):call("get_Position")
    if string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == PB_ID and go:call("get_UpdateSelf") then
        local box = c:get_field("BreakablePhysicsRigidBodyGameObject")
        local pr = box:call("getComponent(System.Type)", sdk.typeof("app.PhysicsRigidbody"))
        local before = safe(pr.call, pr, "get_IsBroken")
        local ok, err
        if PB_HOW == "outside" then ok, err = pcall(pr.call, pr, "setBreakImmediateFromOutSide")
        else
            local bp = box:call("get_Transform"):call("get_Position")
            ok, err = pcall(pr.call, pr, "startBreak(via.vec3)", Vector3f.new(bp.x, bp.y + 0.3, bp.z))
        end
        return string.format("%s: IsBroken before=%s, %s ok=%s %s", PB_ID, tostring(before), PB_HOW, tostring(ok), tostring(err))
    end
end
return "no live crate at " .. tostring(PB_ID)
