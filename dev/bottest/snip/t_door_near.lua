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
-- shut first if an earlier run left it open (2026-11-30: opening an open door changed nothing, so nothing went out)
local SHUT = 474011919
ME.shut_first = c:get_field("DoorState") ~= SHUT
if ME.shut_first then c:call("RequestStateChange", N:get_field("RequestCloseState"):get_data(nil), sp) end
re.on_frame(function()
    if TDN ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if not ME.opened and t > 0.5 and (c:get_field("DoorState") == SHUT or t > 8) then
        ME.opened, ME.open_t, ME.before = true, os.clock(), #ME.sent
        c:call("RequestStateChange", N:get_field("RequestOpenState"):get_data(nil), sp)
    end
    if ME.opened and os.clock() - ME.open_t > 3.5 then
        coop8_send_event = ME.orig
        local n = #ME.sent - ME.before
        ME.result = (n > 0 and "PASS" or "FAIL") .. string.format(" opened next to the bot%s: sent %d time(s) %s (want at least 1)",
            ME.shut_first and " (shut first)" or "", n, ME.sent[ME.before + 1] or "")
    end
end)
return "running 4-12 s"
