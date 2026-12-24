-- _mech_fire.lua (dev only): our mech stands 9 m from Heisenberg with him straight ahead; FIRE = "cannon" fires one real cannon shot
-- (app.CannonRoaderOrder.orderShootCannon). "place" only stands there
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local cfg = coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.CannonRoaderConfigure")))[1]
local e = coop8_enemies.tracked["c02_7_EnemySet_boss/em1310_SpawnInfo"] if not e then return "no boss" end
local b = e.go:call("get_Transform"):call("get_Position")
if FIRE == "place" then
    local w = sdk.get_primary_camera():call("get_WorldMatrix")[2] local n = math.sqrt(w.x * w.x + w.z * w.z)
    local g = cfg:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position")
    p.x, p.z = b.x + w.x / n * 9, b.z + w.z / n * 9 g:call("get_Transform"):call("set_Position", p)
    local cc = g:call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController")) if cc then cc:call("warp") end
else cfg:get_field("<order>k__BackingField"):call("orderShootCannon") end
return string.format("%s hp=%.1f boss %.1f,%.1f", FIRE, e.dc:call("get_health"), b.x, b.z)
