local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root, shown = coop8_ghost_body()
if not root then return "no ghost" end
local mo = root:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local l0 = mo and mo:call("getLayer", 0)
local bank = safe(mo.call, mo, "get_MotionBankAsset")
local jm = safe(mo.call, mo, "get_JointMap")
local p = root:call("get_Transform"):call("get_Position")
return string.format("shown=%s active=%s clip=%s end=%s bank=%s jmap=%s pos=%.2f %.2f %.2f", tostring(shown), tostring(safe(mo.call, mo, "getActiveMotionBankCount")),
  tostring(l0 and safe(l0.call, l0, "get_MotionID")), tostring(l0 and safe(l0.call, l0, "get_EndFrame")), tostring(bank and safe(bank.call, bank, "get_ResourcePath")), tostring(jm and safe(jm.call, jm, "get_ResourcePath")), p.x, p.y, p.z)
