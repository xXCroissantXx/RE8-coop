local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local w = u:call("get_playerGun"):call("get_equipWeaponObject")
if not w then return "no gun in hand" end
local go = w:get_field("<owner>k__BackingField")
local o = {}
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local bank = mo:call("get_MotionBankAsset")
o[#o+1] = "bank asset type " .. bank:get_type_definition():get_full_name() .. " path " .. tostring(pcall(bank.call, bank, "get_ResourcePath") and bank:call("get_ResourcePath"))
local jm = mo:call("get_JointMap")
o[#o+1] = "jointmap type " .. tostring(jm and jm:get_type_definition():get_full_name()) .. " path " .. tostring(jm and pcall(jm.call, jm, "get_ResourcePath") and jm:call("get_ResourcePath"))
local wc = go:call("getComponent(System.Type)", sdk.typeof("app.WwiseContainerApp"))
local t = wc:get_type_definition()
while t and t:get_full_name() ~= "System.Object" do
  for _, m in ipairs(t:get_methods()) do local n = m:get_name() if n:find("Asset") or n:find("Resource") or n:find("Containable") or n:find("Bank") or n:find("Event") then local ps = {} for _, q in ipairs(m:get_param_types()) do ps[#ps+1] = q:get_name() end o[#o+1] = t:get_name() .. "." .. n .. "(" .. table.concat(ps, ",") .. ")->" .. m:get_return_type():get_name() end end
  t = t:get_parent_type()
end
local fx = go:call("getComponent(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager"))
local pf = fx:get_field("DataContainer")
local pt = pf:get_type_definition()
local ms = {} for _, m in ipairs(pt:get_methods()) do ms[#ms+1] = m:get_name() end
o[#o+1] = "Prefab methods: " .. table.concat(ms, " ")
return table.concat(o, "\n")
