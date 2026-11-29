-- dev only: can the friend's body play the third-person pose slots? (layer 1 bound = MotionID set, EndFrame > 0)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root = coop8_ghost_body()
if not root then return "no ghost" end
local mo = root:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
UPT = UPT or { i = 0, out = {} }
local cases = { {2101,100},{2130,100},{2153,100},{2170,100},{2200,100},{2100,100},{2102,100},{2250,100},{2350,100},
                {2101,30},{2130,30},{2153,30},{2100,30} }
UPT.i, UPT.out, UPT.t = 1, {}, os.clock()
re.on_frame(function()
  if not UPT.i or UPT.i > #cases then return end
  local now = os.clock()
  if now - UPT.t < 0.6 then return end
  local c = cases[UPT.i]
  local l1 = mo:call("getLayer", 1)
  if UPT.asked == UPT.i then
    UPT.out[#UPT.out+1] = string.format("slot %d type %d -> id=%s end=%s", c[1], c[2], tostring(safe(l1.call, l1, "get_MotionID")), tostring(safe(l1.call, l1, "get_EndFrame")))
    UPT.i = UPT.i + 1
    UPT.asked = nil
  else
    coop8_ghost_upper(nil)
    UPT.ok = coop8_ghost_upper(c[1], c[2])
    UPT.asked = UPT.i
  end
  UPT.t = now
  if UPT.i > #cases then coop8_ghost_upper(nil) end
end)
return "testing " .. #cases
