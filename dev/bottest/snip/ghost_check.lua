-- Read-only: does the friend's body exist here, is it drawn, where is it, and how far from our player?
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local g = safe(scene.call, scene, "findGameObject(System.String)", "coop8_friend")
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local pp = p:call("get_Transform"):call("get_Position")
if not g then return string.format("NO ghost object; player at %.2f %.2f %.2f", pp.x, pp.y, pp.z) end
local gp = g:call("get_Transform"):call("get_Position")
local mo = safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local l0 = mo and safe(mo.call, mo, "getLayer", 0)
return string.format("ghost drawn=%s at %.2f %.2f %.2f (%.2f m from our player) clip=%s frame=%s", tostring(g:call("get_DrawSelf")),
    gp.x, gp.y, gp.z, math.sqrt((gp.x-pp.x)^2+(gp.y-pp.y)^2+(gp.z-pp.z)^2), tostring(l0 and safe(l0.call, l0, "get_MotionID")), tostring(l0 and safe(l0.call, l0, "get_Frame")))
