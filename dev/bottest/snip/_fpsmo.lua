local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = { B.state() }
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local function visit(go, depth)
  local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
  if mo then
    local s = {}
    for i = 0, (safe(mo.call, mo, "getLayerCount") or 0) - 1 do
      local l = mo:call("getLayer", i)
      local id = safe(l.call, l, "get_MotionID")
      if id and id < 4294967295 then s[#s+1] = string.format("L%d=%s/b%s/%.2f%s", i, id, tostring(safe(l.call, l, "get_MotionBankID")), safe(l.call, l, "get_BlendRate") or -1, safe(l.call, l, "get_Jacked") and "J" or "") end
    end
    out[#out+1] = string.rep(" ", depth) .. go:call("get_Name") .. " Motion active=" .. tostring(safe(mo.call, mo, "getActiveMotionBankCount")) .. " " .. table.concat(s, " ")
  end
  local mf = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
  if mf then out[#out+1] = string.rep(" ", depth) .. go:call("get_Name") .. " has MotionFsm2" end
  if depth >= 2 then return end
  local c = safe(function() return go:call("get_Transform"):call("get_Child") end)
  while c do visit(c:call("get_GameObject"), depth + 1); c = safe(c.call, c, "get_Next") end
end
visit(p, 0)
return table.concat(out, "\n")
