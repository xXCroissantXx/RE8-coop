-- dev only: what the player looks like in first person (meshes, motion bank, layers, clips)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
out[#out+1] = "tps=" .. tostring(sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode"):call(nil))
out[#out+1] = "folder=" .. tostring(safe(function() return p:call("get_Folder"):call("get_Path") end))
local function visit(go, depth)
  local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
  local mp = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
  out[#out+1] = string.rep("  ", depth) .. tostring(go:call("get_Name")) .. (mp and (" mesh=" .. mp) or "") .. (m and (" draw=" .. tostring(safe(m.call, m, "get_DrawDefault"))) or "")
  if depth >= 3 then return end
  local c = safe(function() return go:call("get_Transform"):call("get_Child") end)
  while c do visit(c:call("get_GameObject"), depth + 1); c = safe(c.call, c, "get_Next") end
end
visit(p, 0)
local pm = p:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local bank = pm and safe(pm.call, pm, "get_MotionBankAsset")
out[#out+1] = "bankasset=" .. tostring(bank and safe(bank.call, bank, "get_ResourcePath"))
out[#out+1] = "layers=" .. tostring(safe(pm.call, pm, "getLayerCount")) .. " activebanks=" .. tostring(safe(pm.call, pm, "getActiveMotionBankCount")) .. " targetbank=" .. tostring(safe(pm.call, pm, "get_TargetBankType"))
for i = 0, (safe(pm.call, pm, "getLayerCount") or 1) - 1 do
  local l = pm:call("getLayer", i)
  out[#out+1] = string.format("layer %d motion=%s bank=%s blend=%s", i, tostring(safe(l.call, l, "get_MotionID")), tostring(safe(l.call, l, "get_MotionBankID")), tostring(safe(l.call, l, "get_BlendRate")))
end
for i = 0, math.min((safe(pm.call, pm, "getActiveMotionBankCount") or 0) - 1, 40) do
  local b = safe(pm.call, pm, "getActiveMotionBank", i)
  local r = b and safe(b.call, b, "get_MotionList")
  out[#out+1] = "  bank " .. i .. " " .. tostring(b and (safe(b.call, b, "get_BankID") or "?")) .. " " .. tostring(b and safe(function() return b:call("get_MotionList"):call("get_ResourcePath") end))
end
local ch = p:call("getComponent(System.Type)", sdk.typeof("via.motion.Chain"))
out[#out+1] = "chain=" .. tostring(ch and safe(function() return ch:call("get_ChainAsset"):call("get_ResourcePath") end))
return table.concat(out, "\n")
