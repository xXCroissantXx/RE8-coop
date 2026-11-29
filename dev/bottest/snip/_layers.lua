local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local mo = p:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local out = {}
for i = 0, mo:call("getLayerCount") - 1 do
  local l = mo:call("getLayer", i)
  out[#out+1] = string.format("L%d mask=%s base=%s blendmode=%s blend=%.2f", i, tostring(safe(l.call, l, "get_JointMaskID")), tostring(safe(l.call, l, "get_BaseLayerNo")), tostring(safe(l.call, l, "get_BlendMode")), safe(l.call, l, "get_BlendRate") or -1)
end
return table.concat(out, "\n")
