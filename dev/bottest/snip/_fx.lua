local F = coop8_weapons.F
if not F.go then return "no gun copy" end
local src
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager")):get_elements()) do
  local go = c:call("get_GameObject")
  if go:call("get_Name") == F.info.name and go:get_address() ~= F.go:get_address() then src = c end
end
local pf = src:get_field("DataContainer")
local mgr = F.go:call("getComponent(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager"))
local made = false
if not mgr then
  mgr = F.go:call("createComponent(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager"))
  mgr = mgr:add_ref(); pcall(mgr.call, mgr, ".ctor()") made = true
end
pf:add_ref()
local ok1 = pcall(mgr.set_field, mgr, "DataContainer", pf)
local ok2 = pcall(mgr.set_field, mgr, "DataContainerPath", src:get_field("DataContainerPath"))
local ok3, r3 = pcall(mgr.call, mgr, "requestSetDataContainer", pf, 0, 0)
F.fx = mgr
return "made=" .. tostring(made) .. " set=" .. tostring(ok1) .. "," .. tostring(ok2) .. " requestSet=" .. tostring(ok3) .. " " .. tostring(r3) .. " container now=" .. tostring(mgr:get_field("EPVDataContainerObj") ~= nil)
