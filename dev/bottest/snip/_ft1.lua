local NAME, OX, OZ = "ri3046_Inventory", 0.0, 1.0
local function eff_id(container, element)
  local td = sdk.find_type_definition("via.effect.script.EffectID")
  local v = ValueType.new(td)
  v:set_field("DataContainerIndex", -1)
  v:set_field("ContainerID", container)
  v:set_field("ElementID", element)
  return v
end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local mgr, wgo
for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager")):get_elements()) do
  local go = c:call("get_GameObject")
  if go:call("get_Name") == NAME then mgr, wgo = c, go break end
end
if not mgr then return "no effect manager on " .. NAME end
local m = nil
for _, mm in ipairs(sdk.find_type_definition("via.effect.script.ObjectEffectManager"):get_methods()) do
  local ps = mm:get_param_types()
  if mm:get_name() == "requestEffect" and #ps == 6 and ps[2]:get_full_name() == "via.vec3" then m = mm end
end
local p = B.player():call("get_Transform"):call("get_Position")
local pos = Vector3f.new(p.x + OX, p.y + 1.4, p.z + OZ)
local rot = B.player():call("get_Transform"):call("get_Rotation")
local ok1, r1 = pcall(m.call, m, mgr, eff_id(0, 0), pos, rot, nil, nil, nil)
local ok2, r2 = pcall(m.call, m, mgr, eff_id(1, 0), pos, rot, nil, nil, nil)
return string.format("flash ok=%s %s smoke ok=%s %s at %.1f %.1f %.1f (manager update=%s)", tostring(ok1), tostring(r1), tostring(ok2), tostring(r2), pos.x, pos.y, pos.z, tostring(wgo:call("get_UpdateSelf")))
