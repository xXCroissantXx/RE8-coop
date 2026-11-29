-- Read-only: is this copy on the post-load "F to continue" screen? Returns "FSCREEN ..." only when the
-- loading screen is drawn, SceneTransitionManager is running at MainLoopNo 12, and the player isn't placed yet
-- (none, or at 0,0,0; third person only). In the game F is "interact", so the runner must never press it otherwise.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUISceneLoading"))
local drawn = false
for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
    local go = safe(c.call, c, "get_GameObject")
    if go and safe(go.call, go, "get_DrawSelf") then drawn = true end
end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local loop = stm and safe(stm.get_field, stm, "MainLoopNo")
local running = stm and safe(stm.call, stm, "get_isRunningTransition")
local p = sdk.get_managed_singleton("app.PropsManager")
local go = p and p:get_field("<Player>k__BackingField")
local placed = false
if go and go:call("get_Name") == "pl1000" then
    local v = go:call("get_Transform"):call("get_Position")
    placed = math.abs(v.x) + math.abs(v.y) + math.abs(v.z) > 0.01
end
-- (2026-11-29) in first person the player is already placed on this screen: drawn + running + loop 12 is enough
-- (no transition runs in the game itself)
local f = drawn and running and loop == 12
return string.format("%s drawn=%s running=%s loop=%s placed=%s", f and "FSCREEN" or "no", tostring(drawn), tostring(running), tostring(loop), tostring(placed))
