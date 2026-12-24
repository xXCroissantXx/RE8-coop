-- _mech_put.lua (dev only): our mech to PUT = {x, y, z}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.CannonRoaderConfigure")))[1]
if not m then return "no mech" end
local g = m:call("get_GameObject") local v = Vector3f.new(PUT[1], PUT[2], PUT[3])
g:call("get_Transform"):call("set_Position", v)
local cc = g:call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController"))
if cc then cc:call("warp") end
return "put, controller " .. tostring(cc ~= nil)
