-- dev only: send the friend's push (-10 then -48 after 0.3 s) to a door and log its state changes for 5 s
local id = DOOR_ID
local c = coop8_world.doors[id].c
local function send(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
local ME = { t0 = os.clock(), log = {}, step = 1 }
DSQ = ME
local function st() return string.format("state=%s now=%.1f dest=%.1f front=%s", tostring(c:get_field("DoorState")), c:get_field("NowAngle") or -1, c:get_field("DestAngle") or -1, tostring(c:get_field("IsOpenFront"))) end
ME.log[1] = "0.00 before " .. st()
send("door " .. id .. " 396010129 0 -10.0 -10.0 0")
re.on_frame(function()
  if DSQ ~= ME or ME.done then return end
  local t = os.clock() - ME.t0
  if ME.step == 1 and t > 0.3 then ME.step = 2 send("door " .. id .. " 396010129 0 -48.0 -48.0 0") ME.log[#ME.log + 1] = string.format("%.2f sent -48", t) end
  local s = st()
  if s ~= ME.last then ME.last = s ME.log[#ME.log + 1] = string.format("%.2f %s", t, s) end
  if t > 5 then ME.done = true end
end)
return "sequence on " .. id
