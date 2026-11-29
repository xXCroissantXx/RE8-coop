-- dev only: open a door the game's own way (RequestStateChange + sub-parameters) and watch it for 2.4 s
local id = DOOR_ID or "Door@-64.0,-11.9,-49.9"
local c = coop8_world.doors[id].c
local N = sdk.find_type_definition("app.DoorRequestStateChangeNames")
local req = N:get_field(DOOR_REQ or "RequestOpenState"):get_data(nil)
local sp = sdk.create_instance("app.DoorRequestStateSubParam", true):add_ref()   -- (simplified: the plain call returns nil)
pcall(sp.call, sp, ".ctor")
sp:set_field("Front", DOOR_FRONT ~= false)
sp:set_field("IsOverrideAngle", DOOR_ANGLE ~= nil)
if DOOR_ANGLE then sp:set_field("OverrideAngle", DOOR_ANGLE + 0.0) end
sp:set_field("Immediate", DOOR_IMMEDIATE == true)
local function st() return string.format("state=%s now=%.1f dest=%.1f front=%s", tostring(c:get_field("DoorState")), c:get_field("NowAngle") or -1, c:get_field("DestAngle") or -1, tostring(c:get_field("IsOpenFront"))) end
DP = { log = { "before " .. st() }, t0 = os.clock() }
local ok, err = pcall(c.call, c, "RequestStateChange", req, sp)
DP.log[#DP.log + 1] = "request ok=" .. tostring(ok) .. " " .. tostring(err) .. " -> " .. st()
re.on_frame(function()
  if not DP or DP.done then return end
  local t = os.clock() - DP.t0
  if (#DP.log < 10 and t > (#DP.log - 1) * 0.3) then DP.log[#DP.log + 1] = string.format("%.1fs %s", t, st()) end
  if t > 2.7 then DP.done = true end
end)
return "requested " .. id
