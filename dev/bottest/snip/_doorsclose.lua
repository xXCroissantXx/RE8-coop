-- dev only: close every loaded unlocked door that isn't shut (the game's own close request)
local N = sdk.find_type_definition("app.DoorRequestStateChangeNames")
local req = N:get_field("RequestCloseState"):get_data(nil)
local sp = sdk.create_instance("app.DoorRequestStateSubParam", true):add_ref()
local n = 0
for id, d in pairs(coop8_world.doors) do
  local st = d.c:get_field("DoorState")
  if st ~= 474011919 and not d.c:call("IsLocked") then pcall(d.c.call, d.c, "RequestStateChange", req, sp) n = n + 1 end
end
return "close requested on " .. n
