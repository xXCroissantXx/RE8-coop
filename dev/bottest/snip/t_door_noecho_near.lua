-- t_door_noecho_near.lua (dev test): a door the friend opened closes by itself here a few s later, and our player
-- standing near it (within 4 m) doesn't make that close ours: nothing goes back (playtest 2026-12-05: the friend
-- unlocked and opened sm81_015_WoodDoor_00 with his key; the owner, a few m from it, sent his own copy's close 2.7 s
-- later and it shut on the friend). Once the door is shut here, our own changes go out again.
-- A door stays open while the player is in its keep-open box (DoorCloseColliderGameObject: 4 x 4 x 4 m around the
-- doorway, bot 2026-12-05) and closes by itself once nobody is: the bot stands 3 m out from the doorway, past the box
-- but within 4 m of the door.
local id = NEAR_DOOR
local px, py, pz = id:match("@([-%d%.]+),([-%d%.]+),([-%d%.]+)$")
px, py, pz = tonumber(px), tonumber(py), tonumber(pz)
local box = coop8_world.doors[id] and coop8_world.doors[id].c:get_field("DoorCloseColliderGameObject")
box = box and box:call("getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
box = box and box:call("getColliders", 0):call("get_TransformedShape"):call("get_Box")
if not box then return "FAIL setup: no keep-open box for " .. id end
local m = box:get_field("coord")
local ext = box:get_field("extent")
local ctr, ax, az = m[3], m[0], m[2]
local side = ((px + 1.5 - ctr.x) * az.x + (pz + 1.0 - ctr.z) * az.z) >= 0 and 1 or -1   -- t_door_near's side
local out = ext.z + 1.0
B.warp(ctr.x + az.x * out * side, py, ctr.z + az.z * out * side)
local me = B.player():call("get_Transform"):call("get_Position")
local lx = (me.x - ctr.x) * ax.x + (me.z - ctr.z) * ax.z
local lz = (me.x - ctr.x) * az.x + (me.z - ctr.z) * az.z
local dist = math.sqrt((me.x - px) ^ 2 + (me.z - pz) ^ 2)
if dist > 3.9 or (math.abs(lx) < ext.x + 0.1 and math.abs(lz) < ext.z + 0.1) then
    return string.format("FAIL setup: the bot is %.1f m from the door, %.1f / %.1f m from the doorway (box %.1f)", dist, lx, lz, ext.z)
end
local d = coop8_world.doors[id]
if not d then return "FAIL setup: " .. id .. " isn't loaded here" end
local c = d.c
local SHUT = 474011919
local SHUT_LIKE = { [474011919] = true, [3360157036] = true }
local orig = coop8_send_event
local ME = { t0 = os.clock(), sent = {}, orig = orig, phase = "shut_first" }
TNN = ME
coop8_send_event = function(text)
    if TNN == ME and tostring(text):find("^door " .. id:gsub("%p", "%%%0")) then ME.sent[#ME.sent + 1] = text end
    return orig(text)
end
local N = sdk.find_type_definition("app.DoorRequestStateChangeNames")
local sp = sdk.create_instance("app.DoorRequestStateSubParam", true):add_ref()
sp:set_field("Front", false) sp:set_field("IsOverrideAngle", true) sp:set_field("OverrideAngle", 70.0)
ME.shut_first = c:get_field("DoorState") ~= SHUT
if ME.shut_first then c:call("RequestStateChange", N:get_field("RequestCloseState"):get_data(nil), sp) end
local function finish(verdict, text)
    coop8_send_event = ME.orig
    ME.result = verdict .. " " .. text
end
re.on_frame(function()
    if TNN ~= ME or ME.result then return end
    local now = os.clock()
    local t = now - ME.t0
    local st = c:get_field("DoorState")
    if ME.phase == "shut_first" then
        -- shut, and our last send for it over 2 s ago (else the host keeps its own and ignores the friend's)
        if st == SHUT and now - (coop8_world.doors[id] and coop8_world.doors[id].sent_t or 0) > 2.2 then
            ME.phase, ME.feed_t, ME.feed_n = "friend_open", now, #ME.sent   -- (our own shut-first sends before this)
            for _, h in ipairs(coop8_event_handlers) do pcall(h, "door " .. id .. " 3232296810 0 -70.0 -70.0 0") end
        elseif t > 14 then finish("FAIL", "setup: the door didn't shut first (state " .. tostring(st) .. ")") end
        return
    end
    if ME.phase == "friend_open" then
        if not SHUT_LIKE[st] then ME.opened_here = true end
        if ME.opened_here and st == SHUT then ME.phase, ME.shut_t = "settle", now end
        if not ME.opened_here and now - ME.feed_t > 2 then finish("FAIL", "setup: the friend's open didn't open it here") end
        if now - ME.feed_t > 14 then finish("FAIL", "setup: it didn't close by itself here (state " .. tostring(st) .. ")") end
        return
    end
    if ME.phase == "settle" then
        if now - ME.shut_t > 0.6 then
            ME.echo = #ME.sent - ME.feed_n
            ME.echo_text = table.concat(ME.sent, " | ", ME.feed_n + 1)
            ME.phase, ME.own_t = "own_open", now
            c:call("RequestStateChange", N:get_field("RequestOpenState"):get_data(nil), sp)
        end
        return
    end
    -- our own open went out, and the door is shut again with nothing sent for 2.2 s: the next test's door message
    -- isn't then taken for one made in both games at once (the host keeps its own for 2 s after it sent one)
    if not ME.last_n or ME.last_n ~= #ME.sent then ME.last_n, ME.last_t = #ME.sent, now end
    if now - ME.own_t > 3.5 and ((st == SHUT and now - ME.last_t > 2.2) or now - ME.own_t > 14) then
        local own = #ME.sent - ME.feed_n - ME.echo
        local pass = ME.echo == 0 and own > 0
        finish(pass and "PASS" or "FAIL", string.format("%.1f m from it: the friend's open closed here by itself %.1f s later, sent back %d time(s) %s"
            .. " (want 0); then our own open sent %d (want at least 1)%s", dist, ME.shut_t - ME.feed_t, ME.echo, ME.echo_text, own,
            ME.shut_first and " (shut first)" or ""))
    end
end)
return "running up to 44 s"
