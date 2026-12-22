-- door_event_state.lua (dev probe for t_door_event.py): the first village house's scripted door, as JSON:
-- its logic node, its leaf's motion node / clip / frame / end frame / angle, the door's own angle and state, where our
-- player is and whether an event has it.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "sm81_051_WoodDoor_00_Door_EventOpen4")
if not go then return json.dump_string({ error = "no door" }) end
local function angle(g)
    local j = coop8_elements(g:call("get_Transform"):call("get_Joints"))[2]
    local q = j and j:call("get_LocalRotation")
    return q and math.deg(2 * math.acos(math.min(1, math.abs(q.w)))) or -1
end
local out = { angle = angle(go) }
local bt
for _, c in ipairs(coop8_elements(go:call("get_Components"))) do
    if c:get_type_definition():get_full_name() == "via.behaviortree.BehaviorTree" then bt = c end
end
out.tree = bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 and tostring(safe(bt.call, bt, "getCurrentNodeName", 0)) or nil
local db = go:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))
out.state = db and db:get_field("DoorState")
local ch = go:call("get_Transform"):call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    if g:call("get_Name") == "sm81_051_WoodDoor_00" then
        out.leaf_angle = angle(g)
        local fsm = g:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
        out.leaf_node = fsm and tostring(safe(fsm.call, fsm, "getCurrentNodeName", 0))
        local mo = g:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local L = mo and mo:call("getLayer", 0)
        if L then out.clip, out.frame, out.end_frame = L:call("get_MotionID"), L:call("get_Frame"), L:call("get_EndFrame") end
        local mesh = g:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        out.leaf_drawn = mesh and safe(mesh.call, mesh, "get_DrawDefault")
    end
    ch = ch:call("get_Next")
end
local pl = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
if pl then
    local p = pl:call("get_Transform"):call("get_Position")
    out.px, out.py, out.pz = p.x, p.y, p.z
    local mo = pl:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    out.jacked = mo and mo:call("getLayer", 0):call("get_Jacked") == true
end
out.event = coop8_event_running(os.clock()) == true
out.main = tonumber(coop8_story_flows().c02_1_Main)
return json.dump_string(out)
