-- t_lockin.lua (dev test): when our game locks a door (its story: a barricade, a lock-in fight) with the friend right
-- at it and our player far away outside, our player is moved to the friend (playtest 2026-11-29, BarnFirstHouse:
-- the friend's game ran the lock-in, ours shut its door on the owner outside, nobody could get in).
-- 1) the pure rule; 2) live: a stand-in friend next to a door, the door locked here, the move recorded (no move made).
local out, bad = {}, 0
local f = coop8_world_lockin_pull
if not f then return "FAIL coop8_world_lockin_pull missing" end
local function check(what, door, fr, me, want)
    local got = f(door, fr, me)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
check("friend at the door, me 30 m out", { 0, 0, 0 }, { 2, 0, 1 }, { 30, 0, 0 }, true)
check("me at the door too", { 0, 0, 0 }, { 2, 0, 1 }, { 3, 0, 0 }, false)
check("friend far from the door", { 0, 0, 0 }, { 40, 0, 0 }, { 30, 0, 30 }, false)
check("no friend", { 0, 0, 0 }, nil, { 30, 0, 0 }, false)
-- live
local id = LOCKIN_DOOR
local d = coop8_world.doors[id]
if not d then return "FAIL no door " .. tostring(id) end
local x, y, z = id:match("@([-%d%.]+),([-%d%.]+),([-%d%.]+)$")
x, y, z = tonumber(x), tonumber(y), tonumber(z)
local me = B.player():call("get_Transform"):call("get_Position")
local ME = { t0 = os.clock(), pulls = 0, orig_pos = coop8_friend_pos, orig_go = coop8_go_to_friend }
TLI = ME
coop8_friend_pos = function() return { px = x + 1.5, py = y, pz = z + 1.0, qx = 0, qy = 0, qz = 0, qw = 1 } end
coop8_go_to_friend = function() ME.pulls = ME.pulls + 1 return true end
local N = sdk.find_type_definition("app.DoorRequestStateChangeNames")
local sp = sdk.create_instance("app.DoorRequestStateSubParam", true):add_ref()
d.c:call("RequestStateChange", N:get_field("RequestLockState"):get_data(nil), sp)
re.on_frame(function()
    if TLI ~= ME or ME.result then return end
    if os.clock() - ME.t0 > 2 then
        coop8_friend_pos, coop8_go_to_friend = ME.orig_pos, ME.orig_go
        local locked = d.c:call("IsLocked")
        pcall(d.c.call, d.c, "SetInnerLock", false, false, false)
        pcall(d.c.call, d.c, "RequestStateChange", N:get_field("RequestUnlockState"):get_data(nil), sp)
        local dist = math.sqrt((me.x - x) ^ 2 + (me.z - z) ^ 2)
        ME.result = ((ME.pulls >= 1 and locked) and "PASS" or "FAIL") .. string.format(" door locked=%s, %.0f m away, moves to the friend: %d (want locked, 1+)", tostring(locked), dist, ME.pulls)
    end
end)
return (bad == 0 and "rules PASS" or ("rules FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
