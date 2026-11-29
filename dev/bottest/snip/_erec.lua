-- dev only: record an enemy's animation layers (id / bank / blend) for ERC_SECS s
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local e = coop8_enemies.tracked[ERC_ID]
if not e then return "no enemy " .. tostring(ERC_ID) end
local mo = e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local ME = { t0 = os.clock(), log = {}, last = {}, n = mo:call("getLayerCount") }
ERC = ME
ME.log[1] = "layers=" .. ME.n .. " active banks=" .. tostring(safe(mo.call, mo, "getActiveMotionBankCount")) .. " dyn banks=" .. tostring(safe(mo.call, mo, "getDynamicMotionBankCount"))
re.on_frame(function()
  if ERC ~= ME then return end
  local t = os.clock() - ME.t0
  if t > (ERC_SECS or 15) then return end
  for i = 0, ME.n - 1 do
    local l = mo:call("getLayer", i)
    local id, bk, br = safe(l.call, l, "get_MotionID"), safe(l.call, l, "get_MotionBankID"), safe(l.call, l, "get_BlendRate") or 0
    local s = (id and id < 4294967295 and br > 0.05) and string.format("%d/b%d", id, bk or -1) or "-"
    if ME.last[i] ~= s then ME.last[i] = s ME.log[#ME.log + 1] = string.format("%.2f L%d %s", t, i, s) end
  end
end)
return "recording " .. ERC_ID
