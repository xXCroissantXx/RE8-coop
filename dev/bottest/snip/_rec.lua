-- dev only: record changes in the local player's animation layers (id/bank/blend) for REC_SECS seconds
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local R = { t0 = os.clock(), log = {}, last = {} }
bot.rec = R
re.on_frame(function()
  if bot.rec ~= R then return end
  local now = os.clock()
  if now - R.t0 > (REC_SECS or 20) then return end
  local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
  local mo = p and safe(p.call, p, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
  if not mo then return end
  local bt = safe(mo.call, mo, "get_TargetBankType")
  for i = 0, (safe(mo.call, mo, "getLayerCount") or 0) - 1 do
    local l = mo:call("getLayer", i)
    local id = safe(l.call, l, "get_MotionID")
    local br = safe(l.call, l, "get_BlendRate") or 0
    local s = (id and id < 4294967295 and br > 0.1) and string.format("%d/b%s/t%s%s", id, tostring(safe(l.call, l, "get_MotionBankID")), tostring(bt), safe(l.call, l, "get_Jacked") and "J" or "") or "-"
    if R.last[i] ~= s then R.last[i] = s R.log[#R.log+1] = string.format("%.2f L%d %s", now - R.t0, i, s) end
  end
end)
return "recording"
