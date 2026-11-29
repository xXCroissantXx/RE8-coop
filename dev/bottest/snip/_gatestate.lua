-- dev only, read-only: the gate's colliders / fsm state / relief children right now
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local col = go:call("getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
local fsm = go:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local l0 = mo and mo:call("getLayer", 0)
local kids = {}
local ch = go:call("get_Transform"):call("get_Child")
while ch do local g = ch:call("get_GameObject") local n = g:call("get_Name") if n:find("Relief") then kids[#kids + 1] = n:match("Relief(%a)") .. "=" .. tostring(g:call("get_DrawSelf")) end ch = ch:call("get_Next") end
return string.format("colliders enabled=%s count=%s | gate clip %s frame %.0f | reliefs %s",
    tostring(col and safe(col.call, col, "get_Enabled")), tostring(col and safe(col.call, col, "get_NumColliders")),
    tostring(l0 and safe(l0.call, l0, "get_MotionID")), l0 and safe(l0.call, l0, "get_Frame") or -1, table.concat(kids, " "))
