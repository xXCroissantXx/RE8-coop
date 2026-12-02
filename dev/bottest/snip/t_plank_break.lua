-- t_plank_break.lua (dev test): a barricade the friend kicked down ("fsm <id> End") is broken here too: its colliders
-- off, the plank mesh hidden, its Break_After pieces shown (playtest 2026-11-29: WoodBaricade_00_Break3_00 went
-- InteractCheck -> KickCheck -> End in the owner's game, and the planks stayed, blocking).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local name = PLANK_NAME or "sm83_252_WoodBaricade_00_Break3_00"   -- the playtest's kicked barricade
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = scene:call("findGameObject(System.String)", name)
local p = go:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", name, p.x, p.y, p.z)
local col = go:call("getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
local after
local ch = go:call("get_Transform"):call("get_Child")
while ch do local g = ch:call("get_GameObject") if g:call("get_Name"):find("^Break%d*_After$") then after = g end ch = ch:call("get_Next") end
-- setup: the barricade untouched (its tree back on InteractCheck, the mod's copy of its state with it), then the
-- friend's End a second later
local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "InteractCheck", 0, nil)
pcall(go.call, go, "set_DrawSelf", true)
if col then pcall(col.call, col, "set_Enabled", true) end
if after then pcall(after.call, after, "set_DrawSelf", false) end
-- The barricade has two trees (its logic, via.behaviortree.BehaviorTree, with InteractCheck / KickCheck / End, and a
-- via.motion.MotionFsm2): the friend's kick comes as its logic's state, "fsm <id>#L End" (coop8_gimmicks' tree_kind;
-- 2026-12-02, the plain id's "End" waited for a motion state that never comes)
local twin = go:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2")) ~= nil
local ME = { t0 = os.clock() }
TPB = ME
re.on_frame(function()
    if TPB ~= ME or ME.result then return end
    if os.clock() - ME.t0 > 1.2 and not ME.sent then
        ME.sent = true
        for _, h in ipairs(coop8_event_handlers) do pcall(h, "fsm " .. id .. (twin and "#L" or "") .. " End") end
    end
    if os.clock() - ME.t0 > 3 then
        local col_on = col and safe(col.call, col, "get_Enabled")
        local mesh_on = safe(go.call, go, "get_DrawSelf")
        local after_on = after and safe(after.call, after, "get_DrawSelf")
        ME.result = ((col_on == false and mesh_on == false and after_on == true) and "PASS" or "FAIL") ..
            string.format(" %s after the friend's End: colliders on=%s, planks drawn=%s, broken pieces drawn=%s (want false, false, true)",
                id, tostring(col_on), tostring(mesh_on), tostring(after_on))
    end
end)
return "running 2 s on " .. id
