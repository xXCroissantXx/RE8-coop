local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local pm = p:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local out = {}
local jm = safe(pm.call, pm, "get_JointMap")
out[#out+1] = "jointmap=" .. tostring(jm and jm:get_type_definition():get_full_name()) .. " " .. tostring(jm and safe(jm.call, jm, "get_ResourcePath"))
local bank = safe(pm.call, pm, "get_MotionBankAsset")
out[#out+1] = "bank type=" .. tostring(bank and bank:get_type_definition():get_full_name())
local ch = p:call("getComponent(System.Type)", sdk.typeof("via.motion.Chain"))
local ca = ch and safe(ch.call, ch, "get_ChainAsset")
out[#out+1] = "chain type=" .. tostring(ca and ca:get_type_definition():get_full_name())
for _, tn in ipairs({"via.motion.MotionBankResource","via.motion.MotionBankResourceHolder","via.motion.JointMapResource","via.motion.JointMapResourceHolder","via.motion.ChainResource","via.motion.ChainResourceHolder"}) do
  out[#out+1] = tn .. " " .. tostring(sdk.find_type_definition(tn) ~= nil)
end
return table.concat(out, "\n")
