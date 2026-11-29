-- t_door_near.lua (dev test): our own player's door change (the player within 4 m) is still sent to the friend.
local id = NEAR_DOOR
local x, y, z = id:match("@([-%d%.]+),([-%d%.]+),([-%d%.]+)$")
B.warp(tonumber(x) + 1.5, tonumber(y), tonumber(z) + 1.0)
local c = coop8_world.doors[id].c
local orig = coop8_send_event
local ME = { t0 = os.clock(), sent = {}, orig = orig }
TDN = ME
coop8_send_event = function(text)
    if tostring(text):find("^door " .. id:gsub("%p", "%%%0")) then ME.sent[#ME.sent + 1] = text end
    return orig(text)
end
local N = sdk.find_type_definition("app.DoorRequestStateChangeNames")
local sp = sdk.create_instance("app.DoorRequestStateSubParam", true):add_ref()
sp:set_field("Front", false) sp:set_field("IsOverrideAngle", true) sp:set_field("OverrideAngle", 70.0)
re.on_frame(function()
    if TDN ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if t > 0.5 and not ME.opened then ME.opened = true c:call("RequestStateChange", N:get_field("RequestOpenState"):get_data(nil), sp) end
    if t > 4 then
        coop8_send_event = ME.orig
        ME.result = (#ME.sent > 0 and "PASS" or "FAIL") .. string.format(" opened next to the bot: sent %d time(s) %s (want at least 1)", #ME.sent, ME.sent[1] or "")
    end
end)
return "running 4 s"
