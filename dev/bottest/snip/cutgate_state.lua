-- cutgate_state.lua (dev probe for t_cut_gate.py): the village's bolt-cutter gate
-- (sm81_154_FenceGate_00_DoubleDoor_CutOpen), as JSON: its key slot's node, the chain (drawn, motion node, clip,
-- frame), the cutters (drawn, motion node), both doors (state, locked, angle), our player (place, in an event).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = sc:call("findGameObject(System.String)", "sm81_154_FenceGate_00_DoubleDoor_CutOpen")
if not gate then return json.dump_string({ error = "no gate" }) end
local out = {}
local function drawn(g)
    local mesh = g:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    return g:call("get_DrawSelf") == true and g:call("get_UpdateSelf") == true, mesh and safe(mesh.call, mesh, "get_DrawDefault")
end
local function motion(g, key)
    local fsm = g:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
    out[key .. "_node"] = fsm and tostring(safe(fsm.call, fsm, "getCurrentNodeName", 0))
    local mo = g:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local L = mo and safe(mo.call, mo, "getLayer", 0)
    if L then out[key .. "_clip"], out[key .. "_frame"], out[key .. "_end"] = L:call("get_MotionID"), L:call("get_Frame"), L:call("get_EndFrame") end
    out[key .. "_drawn"], out[key .. "_mesh"] = drawn(g)
end
local function walk(tr, depth)
    local ch = tr:call("get_Child")
    while ch do
        local g = ch:call("get_GameObject")
        local n = g:call("get_Name")
        if n == "Fsm_KeyUse" then
            local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            out.slot = bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 and tostring(safe(bt.call, bt, "getCurrentNodeName", 0)) or nil
        elseif n == "Door_L" or n == "Door_R" then
            local db = g:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))
            local k = n == "Door_L" and "l" or "r"
            out[k .. "_state"] = db and db:get_field("DoorState")
            out[k .. "_locked"] = db and safe(db.call, db, "IsLocked")
            out[k .. "_angle"] = db and safe(db.call, db, "get_NowAngle")
        elseif n == "sm80_423_CutChain_00_CutChain" then
            motion(g, "chain")
            local cp = g:call("get_Transform"):call("get_Position")
            out.chain_x, out.chain_y, out.chain_z = cp.x, cp.y, cp.z
        elseif n == "sm90_056_ChainCutter_00_Set" then
            motion(g, "cutter")
        end
        if depth < 3 then walk(ch, depth + 1) end
        ch = ch:call("get_Next")
    end
end
walk(gate:call("get_Transform"), 0)
local pl = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
if pl then
    local p = pl:call("get_Transform"):call("get_Position")
    out.px, out.py, out.pz = p.x, p.y, p.z
    local mo = pl:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    out.jacked = mo and mo:call("getLayer", 0):call("get_Jacked") == true
end
out.event = coop8_event_running(os.clock()) == true
-- the mod's copy of an event's tool (the cutters in the game that doesn't cut): shown, clip, frame, end, place
out.tool = coop8_gimmicks_tool_state and coop8_gimmicks_tool_state() or nil
return json.dump_string(out)
