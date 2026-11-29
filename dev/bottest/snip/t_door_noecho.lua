-- t_door_noecho.lua (dev test): a door the friend opened closes by itself here a few s later; with our player not
-- near it (> 4 m) that is not sent back (it shut doors on the friend, playtest 2026-11-29). Our own player's
-- door changes still go out (checked by the walk test).
local id = NOECHO_DOOR or "Door@-64.0,-11.9,-49.9"
local p = B.player():call("get_Transform"):call("get_Position")
local x, y, z = id:match("@([-%d%.]+),([-%d%.]+),([-%d%.]+)$")
local dist = math.sqrt((p.x - tonumber(x)) ^ 2 + (p.z - tonumber(z)) ^ 2)
if dist <= 4 then return string.format("FAIL setup: the bot is %.1f m from %s (needs > 4)", dist, id) end
local orig = coop8_send_event
local ME = { t0 = os.clock(), sent = {}, orig = orig }
TNE = ME
coop8_send_event = function(text)
    if tostring(text):find("^door " .. id:gsub("%p", "%%%0")) then ME.sent[#ME.sent + 1] = text end
    return orig(text)
end
for _, h in ipairs(coop8_event_handlers) do pcall(h, "door " .. id .. " 3232296810 1 60.0 60.0 0") end
re.on_frame(function()
    if TNE ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    local c = coop8_world.doors[id] and coop8_world.doors[id].c
    local st = c and c:get_field("DoorState")
    if st == 3360157036 or st == 474011919 then ME.closed_here = true end
    if t > 6 then
        coop8_send_event = ME.orig
        ME.result = ((#ME.sent == 0 and ME.closed_here) and "PASS" or "FAIL") ..
            string.format(" %.1f m away: closed here by itself=%s, sent back %d time(s) %s (want closed, 0 sent)", dist,
                tostring(ME.closed_here == true), #ME.sent, table.concat(ME.sent, " | "))
    end
end)
return string.format("running 6 s (%.1f m from %s)", dist, id)
