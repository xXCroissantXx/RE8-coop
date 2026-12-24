-- _mech_shell.lua (dev only): shells of our mech, let off in front of Heisenberg at his middle: SHELL = { cannon = true|false, n = how many, every = seconds }.
-- (the camera decides where the mech's own trigger aims, and a bot can't turn it; the shell itself is the game's: app.CannonRoaderBulletCore.activate)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local cfg = coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.CannonRoaderConfigure")))[1]
local m = sdk.find_type_definition("app.CannonRoaderBulletCore"):get_method("activate(via.vec3, via.Quaternion, via.GameObject, System.Boolean, System.Single, via.GameObject)")
local names = {} for i, n in ipairs(m:get_param_names()) do names[i] = n end
local own = cfg:call("get_GameObject")
MECH_LEFT, MECH_NEXT, MECH_EVERY, MECH_CANNON = SHELL.n, 0, SHELL.every or 0.1, SHELL.cannon
MECH_SHOT = function()
    local e = coop8_enemies.tracked["c02_7_EnemySet_boss/em1310_SpawnInfo"] if not e then return end
    local t = e.go:call("get_Transform") local b, f = t:call("get_Position"), t:call("get_AxisZ")
    local from = Vector3f.new(b.x + f.x * 9, b.y + 3.0, b.z + f.z * 9)
    local a = math.atan(-f.x, -f.z) local q = t:call("get_Rotation") q.x, q.y, q.z, q.w = 0, math.sin(a / 2), 0, math.cos(a / 2)
    for _, k in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.CannonRoaderBulletCore")))) do
        if not k:call("get_isActive") then k:call("get_GameObject"):call("set_UpdateSelf", true) k:call("get_GameObject"):call("set_DrawSelf", true)
            MECH_OK, MECH_ERR = pcall(m.call, m, k, from, q, own, MECH_CANNON, 60.0, own) return end
    end
end
if not MECH_HOOKED then MECH_HOOKED = true
    re.on_pre_application_entry("UpdateBehavior", function() if (MECH_LEFT or 0) > 0 and os.clock() >= MECH_NEXT then MECH_LEFT, MECH_NEXT = MECH_LEFT - 1, os.clock() + MECH_EVERY pcall(MECH_SHOT) end end)
end
return table.concat(names, ",")
