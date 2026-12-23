-- coop8_world.lua: village-coop, shared doors (more of the world to come). Design from Molded Together's
-- coop_world.lua (RE7): a door one player opens or shuts does the same in the friend's game.
-- RE8 facts (NOTES.md, 2026-11-27):
--   * Doors are app.DoorBehavior components. They don't move, so "<object name>@<x>,<y>,<z>" is the same id on
--     both PCs. Fields: DoorState (a hash: 474011919 shut, 2329368004 -> 171654102 ajar, 887278378 -> 3232296810
--     open, 3360157036 while it shuts, 396010129 pushed open by walking into it), IsOpenFront, NowAngle,
--     DestAngle; IsLocked().
--   * (2026-11-29) Doors are moved with the game's own RequestStateChange(DoorRequestStateChangeNames.Request*State,
--     DoorRequestStateSubParam{Front, IsOverrideAngle, OverrideAngle}); ChangeStateUpdate(state, forceRequest, type)
--     let most doors snap back to shut (see apply). Doors close by themselves after a while, in every game.
--   * Only changes our own player made are sent (the player near the door), plus locks / unlocks: a door that
--     closes by itself here after the friend opened it must not shut the friend's (playtest 2026-11-29), even with
--     our player near it (2026-12-05): a door the friend opened is the friend's until our player pushes it or it
--     is shut here again.
-- Event (coop8_ghost.lua's reliable channel):
--   door <id> <state> <front 0|1> <angle> <dest angle> <locked 0|1>
--
-- SAFETY RULE (see coop8_enemies.lua): never call anything on an object the game may have destroyed (areas unload
-- as you walk). Every time doors are looked at, the list is read from the scene again and each door we know is
-- checked against it by address first.

local GEN = (coop8_world_gen or 0) + 1
coop8_world_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_world] " .. tostring(msg)) end end

local POLL_EVERY = 0.1       -- s between looks at the loaded doors
local SEND_EVERY = 0.25      -- s: at most this often per door while it moves
local ANGLE_STEP = 3.0       -- degrees a door's target must change before it is sent again
local APPLY_GUARD = 1.5      -- s: a change we made on the friend's word isn't sent back

-- door_sp: each door's request sub-parameter object by door id, kept for the session (and over a script reload)
coop8_world = { doors = {}, pending = {}, sent = 0, applied = 0, door_sp = (coop8_world and coop8_world.door_sp) or {} }
local W = coop8_world
-- the load is over: LOAD_OVER s in play (coop8_story.lua). Until then the save's states are still going back onto the doors
-- (a lock among them was sent to the friend as ours, review 2026-12-21).
local LOAD_OVER = 2.0
local function load_over(now) return coop8_play_for == nil or coop8_play_for(now) >= LOAD_OVER end
coop8_world_forget = coop8_world_forget or {}
coop8_world_forget.world = function(whose)
    if coop8_world_gen ~= GEN or whose ~= "theirs" then return end
    for _, k in ipairs({ "pending", "pending_unlock" }) do for id in pairs(W[k] or {}) do W[k][id] = nil end end
end

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end
local function read(c)
    return { state = safe(c.get_field, c, "DoorState"), front = safe(c.get_field, c, "IsOpenFront") == true,
        angle = safe(c.get_field, c, "NowAngle") or 0, dest = safe(c.get_field, c, "DestAngle") or 0,
        locked = safe(c.call, c, "IsLocked") == true }
end

local CLOSED = 474011919
local OPEN_ANGLE = 90.0   -- degrees: doors opened in game ended at 92-96 (front, +) or -83..-90 (back), owner's log 2026-11-29
local OPEN_LIKE = { [3232296810] = true, [887278378] = true, [396010129] = true }   -- open, opening, pushed
local OPENING, OPEN, PUSHED = 887278378, 3232296810, 396010129
local PUSH_MIN = 60.0     -- degrees: a pushed door swings at least this far here
local AJAR = { [171654102] = true, [2329368004] = true }
local SHUT_LIKE = { [474011919] = true, [3360157036] = true }                        -- shut, shutting
-- what a door does by itself once something opened it: it swings, then shuts when no player is in its keep-open box
-- (DoorCloseColliderGameObject, 4 x 4 x 4 m around the doorway). Not "pushed": only a player walking into it does that.
local MOTION = { [OPENING] = true, [OPEN] = true, [171654102] = true, [2329368004] = true, [474011919] = true, [3360157036] = true }
local REQ = {}
-- One sub-parameter object per door, made once and kept (the door may still read it after the call; nothing the
-- game might use is ever thrown away while it runs - the friend's crash, 2026-11-29, came right after objects were).
-- Kept by door id in W.door_sp: a door's entry here is made again each time the door loads, and one object per
-- entry made a new one on every visit, never released (review M9, 2026-11-29).
local function door_request(d, name, front, angle)
    if REQ[name] == nil then
        local N = sdk.find_type_definition("app.DoorRequestStateChangeNames")
        local f = N and N:get_field(name)
        REQ[name] = (f and safe(f.get_data, f, nil)) or false
    end
    if not REQ[name] then return false end
    if not d.sp then d.sp = W.door_sp[d.id] end
    if not d.sp then
        local sp = sdk.create_instance("app.DoorRequestStateSubParam", true)   -- (the plain call returns nil)
        if not sp then return false end
        d.sp = sp:add_ref()
        W.door_sp[d.id] = d.sp
        W.door_sp_made = (W.door_sp_made or 0) + 1
        -- (no ".ctor" call: its only constructor takes 11 arguments; the 0-argument call never ran and only logged
        --  "Invalid number of arguments ... DoorRequestStateSubParam..ctor". The fields are set below.)
    end
    pcall(d.sp.set_field, d.sp, "Front", front == true)
    pcall(d.sp.set_field, d.sp, "Immediate", false)
    pcall(d.sp.set_field, d.sp, "IsOverrideAngle", angle ~= nil)
    -- a size: Front picks the side (bot test: Front=false with 48 swung to -48; with -48 it swung to +48)
    pcall(d.sp.set_field, d.sp, "OverrideAngle", math.abs(angle or 0) + 0.0)
    return pcall(d.c.call, d.c, "RequestStateChange", REQ[name], d.sp)
end
-- (audit 2026-12-18) the friend's shut is applied only while our player isn't at the door: their game shut it by itself
-- once they were out of its keep-open box (2-4 m past the hinge: still "near" there, so it was sent), and it shut on
-- our player in the doorway. Ours keeps it open while we're in its box and shuts it by itself once we're out.
function coop8_world_close_here(cur_state, me_near)
    return not SHUT_LIKE[cur_state] and not me_near
end
local function apply(d, m)
    local cur = read(d.c)
    -- The friend opened this door while standing at it: their body puts a hand on it (coop8_ghost.lua gesture).
    if cur.state == CLOSED and m.state ~= CLOSED and coop8_ghost_gesture and coop8_friend_pos then
        local s = coop8_friend_pos(os.clock())
        local go = safe(d.c.call, d.c, "get_GameObject")
        local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
        if s and p and (s.px - p.x) ^ 2 + (s.pz - p.z) ^ 2 < 2.5 * 2.5 and math.abs(s.py - p.y) < 2 then
            pcall(coop8_ghost_gesture, 3160, 1.0)
        end
    end
    d.applying = os.clock()
    -- Locks (2026-11-27): every locked door near the house was an inner lock (one-way bolts, a crank key door:
    -- DoorFunction_Lock.nowInnerLock); one the owner had unlocked stayed locked in the bot's game
    -- (Door@89.9,-27.0,114.8). DoorBehavior.SetInnerLock(false, false, false) unlocked it for good. Only unlocks
    -- are applied: locking a door under a player could shut them in.
    if cur.locked and not m.locked then
        local ok = pcall(d.c.call, d.c, "SetInnerLock", false, false, false)
        log("door " .. d.id .. ": unlocked (friend's), ok=" .. tostring(ok))
    end
    -- The friend's door state, applied with the game's own door requests (2026-11-29, bot B at the castle door
    -- Door@-64.0,-11.9,-49.9): ChangeStateUpdate(state, ...) let the door snap back to shut within 0.3 s (its 2nd
    -- argument is forceRequest, not the side, which the old code passed), so pushed doors started from shut at
    -- every update and an "open, angle 0" door stayed shut (playtest). DoorBehavior.RequestStateChange(
    -- DoorRequestStateChangeNames.RequestOpenState, sub) with sub.Front / IsOverrideAngle / OverrideAngle swings it
    -- to that side and angle (60 degrees in 1.5 s); doors then close by themselves, as in play.
    --   open, opening, pushed (396010129: walked into) -> open request to the friend's angle (its own 90 if the
    --     friend's said 0: some doors keep their swing elsewhere, Door_Prologue sent "open, 0, 0");
    --   ajar -> little-open request; shut, shutting -> close request; any other state (2304963444 at scene
    --   starts...) is left alone: locking is never applied, only unlocking (above).
    local angle = (math.abs(m.dest) >= 1 and m.dest) or (math.abs(m.angle) >= 1 and m.angle) or nil
    local ok
    if OPEN_LIKE[m.state] then
        -- A push (or opening) arrives as quick steps 0.3 s apart (-10, -48, -87, then open -97: owner's log); a small
        -- first step opened the door to 10 degrees, finished at once, and the next steps were then ignored (an open
        -- door takes no new target). So a push swings the door in one go, at least PUSH_MIN, raised while it swings.
        local want_angle = angle or (m.front and OPEN_ANGLE or -OPEN_ANGLE)
        if m.state ~= OPEN and math.abs(want_angle) < PUSH_MIN then want_angle = (want_angle < 0 and -1 or 1) * PUSH_MIN end
        if cur.state == OPENING and cur.front == m.front then
            -- still swinging this way: it turns toward its DestAngle, so the target is moved (bot test: -10 moved to
            -- -48 mid-swing ended at -48); a finished open door ignores DestAngle and takes a new request below
            local now_dest = math.abs(safe(d.c.get_field, d.c, "DestAngle") or 0)
            ok = math.abs(want_angle) <= now_dest or pcall(d.c.set_field, d.c, "DestAngle", (m.front and 1 or -1) * math.abs(want_angle) + 0.0)
        elseif not m.locked then
            ok = door_request(d, "RequestOpenState", m.front, want_angle)
            -- some doors swing one way only and ignore a request for the other side (bot B, 2026-11-29: a wood door
            -- did nothing for Front=true, swung for Front=false): if no swing starts, poll() tries the other side
            if ok then d.open_try = { t = os.clock(), front = m.front, angle = want_angle, n = 1, state = m.state } end
        end
    elseif AJAR[m.state] then
        ok = door_request(d, "RequestLittleOpenState", m.front, angle)
    elseif SHUT_LIKE[m.state] then
        local near = coop8_world_near_me and coop8_world_near_me(d.id)
        if coop8_world_close_here(cur.state, near) then ok = door_request(d, "RequestCloseState", m.front, nil)
        elseif near and not SHUT_LIKE[cur.state] then log("door " .. d.id .. ": the friend's shut left to this game (our player is at it)") end
    end
    -- The friend opened it: how it swings and shuts here from now on is the friend's, not ours, even with our player
    -- a few m away (playtest 2026-12-05: the friend opened a locked door with his key; the owner's copy shut by
    -- itself 2.7 s later, the owner 2-4 m from it, past its keep-open box, so his game sent that and it shut on the
    -- friend). Ours again once our player pushes it or it is shut here (poll).
    if OPEN_LIKE[m.state] or AJAR[m.state] then d.friend_open = { t = os.clock(), seen_open = not SHUT_LIKE[cur.state] } end
    if ok == false then             -- no request objects here: the old way
        pcall(d.c.call, d.c, "ChangeStateUpdate", m.state, false, 0)
        pcall(d.c.set_field, d.c, "DestAngle", (angle or 0) + 0.0)
    end
    W.applied = W.applied + 1
    if cur.state ~= m.state then log(string.format("door %s: %s -> %s (friend's), angle %.0f", d.id, tostring(cur.state), tostring(m.state), m.dest)) end
end

-- The doors loaded right now, each confirmed against the scene (by address). False when the scene can't be read.
-- Two doors of one name in one place (2026-12-22, Shadows of Rose's lab: two versions of a door, one switched off; the last in the
-- list was followed, and the other one's unlock was never sent): the one the game runs. Pure: take the new one instead?
function coop8_world_door_pick(old_on, new_on) return old_on == nil or (new_on == true and old_on ~= true) end
local function runs(c)
    local go = safe(c.call, c, "get_GameObject")
    return go ~= nil and safe(go.call, go, "get_Update") == true
end
local door_ids, ids_t, valid_t, valid_ok = {}, -100, -1, false
local full_t = -100                                -- when the last scan was
local function validate(now)
    if now - valid_t < 0.002 then return valid_ok end
    valid_t, valid_ok = now, false
    W.scans = (W.scans or 0) + 1
    local list = find_all("app.DoorBehavior")
    if not list then return false end
    if now - ids_t > 5 then ids_t = now door_ids = {} end
    local live = {}
    for _, c in ipairs(list) do
        local a = safe(c.get_address, c)
        if a then
            local id = door_ids[a]
            if not id then
                local go = safe(c.call, c, "get_GameObject")
                local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
                if p then
                    id = string.format("%s@%.1f,%.1f,%.1f", tostring(go:call("get_Name")):gsub("%s", "_"), p.x, p.y, p.z)
                    door_ids[a] = id
                end
            end
            local twin = id and live[id]
            if id and (not twin or coop8_world_door_pick(runs(twin.c), runs(c))) then live[id] = { c = c, a = a } end
        end
    end
    for id, d in pairs(W.doors) do
        if not live[id] or live[id].a ~= d.a then W.doors[id] = nil end
    end
    local steady = load_over(now)
    for id, l in pairs(live) do
        local d = W.doors[id]
        if d then d.c = l.c
        else
            d = { id = id, c = l.c, a = l.a, last = read(l.c), sent_t = 0 }
            W.doors[id] = d
        end
        if steady and (W.pending[id] or (W.pending_unlock and W.pending_unlock[id])) then
            local m = W.pending[id]       -- the friend moved this door before it was loaded here
            if m then W.pending[id] = nil apply(d, m) end
            if W.pending_unlock and W.pending_unlock[id] then
                W.pending_unlock[id] = nil
                if read(d.c).locked then pcall(d.c.call, d.c, "SetInnerLock", false, false, false) end
            end
        end
    end
    valid_ok, full_t = true, now
    return true
end
-- The doors we know, confirmed without searching the scene (2026-12-23, profile: 1.2 ms, ten times a second): one that is still
-- there is the same door (get_Valid answers for a destroyed one too; nothing else is asked of one). New ones are found by the
-- scan, DOOR_SCAN s apart; whatever looks a door up by its id still scans (validate).
local DOOR_SCAN = 0.5
function W.confirm(now)
    if not valid_ok or not coop8_alive or now - full_t >= DOOR_SCAN or now < full_t then return validate(now) end
    for id, d in pairs(W.doors) do
        if not coop8_alive(d.c) then W.doors[id] = nil end
    end
    return true
end

local DOOR_NEAR, DOOR_NEAR_Y = 4.0, 3.0          -- m: our player this near a door counts as the one moving it
local function my_pos()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    return go and safe(function() return go:call("get_Transform"):call("get_Position") end)
end
local door_xyz = {}
local function near_door(id, me)
    local p = door_xyz[id]
    if p == nil then
        local x, y, z = tostring(id):match("@([-%d%.]+),([-%d%.]+),([-%d%.]+)$")
        p = x and { tonumber(x), tonumber(y), tonumber(z) } or false
        door_xyz[id] = p
    end
    if not p then return true end            -- unknown place: as before
    if not me then return false end
    return (me.x - p[1]) ^ 2 + (me.z - p[3]) ^ 2 <= DOOR_NEAR * DOOR_NEAR and math.abs(me.y - p[2]) <= DOOR_NEAR_Y
end
-- our player at this door (its keep-open box); false when either place is unknown
function coop8_world_near_me(id)
    local me = my_pos()
    if not me then return false end
    near_door(id, nil)
    return door_xyz[id] and near_door(id, me) or false
end
-- Lock-ins (2026-11-29, playtest, the barricade house c02_1_BarnFirstHouse): the friend's game ran a story that
-- shuts the player in a room (door kept shut and locked for a fight); shared, it locked the door here with the owner
-- outside, and nobody could get in. Now when our game locks a door with the friend right at it (LOCKIN_FRIEND m)
-- and our player far from both (LOCKIN_ME m), our player is moved to the friend, as if they had been in the room
-- together. Pure rule (positions as {x, y, z}; friend nil = not connected):
local LOCKIN_FRIEND, LOCKIN_ME, LOCKIN_DY = 8.0, 12.0, 3.0
function coop8_world_lockin_pull(door, friend, me)
    if not (door and friend and me) then return false end
    local function d2(a, b) return (a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2 end
    if d2(door, friend) > LOCKIN_FRIEND ^ 2 or math.abs(door[2] - friend[2]) > LOCKIN_DY then return false end
    return d2(door, me) > LOCKIN_ME ^ 2 and d2(friend, me) > LOCKIN_ME ^ 2
end
local pull_t = -100
local pull_wait = nil                -- { door id, t }: the friend was falling or had just died, tried again for 10 s
local function lockin_with(id, me, now)
    local s = coop8_friend_pos and coop8_friend_pos(now)
    local door = door_xyz[id]
    if door == nil then near_door(id, nil) door = door_xyz[id] end
    if not (s and door and me) then return end
    if coop8_world_lockin_pull(door, { s.px, s.py, s.pz }, { me.x, me.y, me.z }) and now - pull_t > 20 then
        if coop8_goto_block_now and coop8_goto_block_now(now) then pull_wait = { id, now } return end
        pull_t = now
        local ok = coop8_go_to_friend and pcall(coop8_go_to_friend, now)
        log("door " .. id .. " locked here with the friend at it and us outside: moved to the friend, ok=" .. tostring(ok))
    end
end
local function lockin_check(id, me, now)          -- (whichever friend is at the door)
    pull_wait = nil
    if coop8_each_friend then coop8_each_friend(lockin_with, id, me, now) else lockin_with(id, me, now) end
end
local function door_line(id, cur)
    return string.format("door %s %d %d %.1f %.1f %d", id, cur.state, cur.front and 1 or 0, cur.angle, cur.dest, cur.locked and 1 or 0)
end
-- The world check (coop8_check.lua) asks for the line this driver would send for a door now (its DoorBehavior
-- component): the door's own state, nil for a component that is no door we know.
function coop8_world_event_for(c)
    if coop8_world_gen ~= GEN or not c then return nil end
    local a = safe(c.get_address, c)
    if not a or not validate(os.clock()) then return nil end
    for id, d in pairs(W.doors) do
        if safe(d.c.get_address, d.c) == a then
            local cur = read(d.c)
            return cur.state and door_line(id, cur) or nil
        end
    end
    return nil
end
local poll_t = 0
local function poll(now)
    if now - poll_t < POLL_EVERY then return end
    poll_t = now
    if not W.confirm(now) then return end
    local me, steady = my_pos(), load_over(now)
    local pw = pull_wait
    if pw then
        lockin_check(pw[1], me, now)
        if pull_wait then pull_wait = now - pw[2] < 10 and pw or nil end
    end
    for id, d in pairs(W.doors) do
        local cur = read(d.c)
        local tr = d.open_try
        if tr then
            if not SHUT_LIKE[cur.state] then d.open_try = nil                   -- it swings
            elseif now - tr.t > 0.25 then
                if tr.n == 1 then
                    tr.n, tr.t = 2, now
                    door_request(d, "RequestOpenState", not tr.front, tr.angle)
                else                                                           -- neither side: the old way
                    d.open_try = nil
                    pcall(d.c.call, d.c, "ChangeStateUpdate", tr.state, false, 0)
                    pcall(d.c.set_field, d.c, "DestAngle", (tr.front and 1 or -1) * math.abs(tr.angle) + 0.0)
                end
                d.applying = now
            end
        end
        local fo = d.friend_open
        if fo then
            if not SHUT_LIKE[cur.state] then fo.seen_open = true end
            -- our player walked into it, or something other than a door's own swing (a scene): ours from here
            if cur.state == PUSHED or (cur.state and not MOTION[cur.state]) then d.friend_open, fo = nil, nil end
        end
        if not steady then
            d.last = cur                    -- (the load still puts the saved states back: a lock isn't anyone's doing)
        elseif d.applying then
            if now - d.applying > APPLY_GUARD then d.applying = nil end
            d.last = cur                    -- what the friend's change did here is the new baseline
        else
            local l = d.last
            -- A door the friend opened, seen shutting here, then opening again: someone here opened it (a door doesn't
            -- open again by itself, and the friend's next change comes as d.applying). Ours from here. Shut for less
            -- than a look (POLL_EVERY) it was never seen shut, and our own opening was kept as the friend's swing and
            -- never sent (bot A 2026-12-20: shut one frame, opened again; t_door_near after the friend's door tests).
            if fo and fo.seen_open and SHUT_LIKE[l.state] and (cur.state == OPENING or cur.state == OPEN) then d.friend_open, fo = nil, nil end
            local changed = cur.state ~= l.state or cur.front ~= l.front or cur.locked ~= l.locked
                or math.abs(cur.dest - l.dest) >= ANGLE_STEP
            if cur.locked and not l.locked then lockin_check(id, me, now) end
            -- only what our own player did: near the door, or a lock / unlock (a door closing by itself here after
            -- the friend opened it shut it on the friend, playtest 2026-11-29); anything else is just the baseline,
            -- and so is a door the friend opened swinging and shutting by itself here (fo, above)
            if changed and cur.locked == l.locked and (fo or not near_door(id, me)) then
                d.last = cur
            elseif changed and now - d.sent_t >= SEND_EVERY and cur.state then
                d.sent_t = now
                d.last = cur
                if coop8_send_event then
                    coop8_send_event(door_line(id, cur))
                    W.sent = W.sent + 1
                end
            end
        end
        -- shut here again after the friend's opening (or it never opened: 3 s): what comes next is ours again
        if fo and cur.state == CLOSED and (fo.seen_open or now - fo.t > 3) then d.friend_open = nil end
    end
end

coop8_resync_providers = coop8_resync_providers or {}
-- (audit 2026-12-18) only doors found in the scene now: one kept from an unloaded area is freed memory
function coop8_world_resync()
    if coop8_world_gen ~= GEN then return nil end
    if not validate(os.clock()) then return {} end
    local out = {}
    for id, d in pairs(W.doors) do
        local cur = read(d.c)
        if cur.state and cur.state ~= 474011919 then
            out[#out + 1] = door_line(id, cur)
        elseif not cur.locked and safe(d.c.call, d.c, "IsInnerLockDoor") == true then
            out[#out + 1] = "doorunlock " .. id
        end
    end
    return out
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()   -- (this load's only: GEN)
    if coop8_world_gen ~= GEN then return nil end
    return coop8_world_resync()
end

coop8_event_handlers = coop8_event_handlers or {}
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "door doorunlock") end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_world_gen ~= GEN then return end
    local uid = text:match("^doorunlock (%S+)$")
    if uid then
        local d = validate(os.clock()) and W.doors[uid] or nil
        if d and read(d.c).locked then
            local ok = pcall(d.c.call, d.c, "SetInnerLock", false, false, false)
            log("door " .. uid .. ": unlocked (friend's, re-sync), ok=" .. tostring(ok))
        elseif not d then W.pending_unlock = W.pending_unlock or {} W.pending_unlock[uid] = true end
        return
    end
    local id, st, fr, an, de, lk = text:match("^door (%S+) (%d+) ([01]) (-?[%d%.]+) (-?[%d%.]+) ([01])$")
    if not id then return end
    local m = { state = tonumber(st), front = fr == "1", angle = tonumber(an), dest = tonumber(de), locked = lk == "1" }
    local d = validate(os.clock()) and W.doors[id] or nil
    -- Both games changed this door at about the same time (2026-11-27, Chapter3_2: the story opened Door@-62.3,
    -- -33.0,105.0 in both, each from its own side; each then took the other's side, and they stayed different).
    -- Then the host's version wins: the host keeps its own, the other game takes the host's.
    -- (between two guests: the one with the lower id, coop8_wins_over)
    if d and os.clock() - (d.sent_t or 0) < 2.0 and coop8_wins_over and coop8_wins_over(from) then
        log("door " .. id .. ": changed in both games at once; this game's stands, it keeps its own")
        return
    end
    from = from or 1
    if d and coop8_guests_crossed and coop8_guests_crossed(from, d.from, os.clock() - (d.from_t or 0)) then
        log("door " .. id .. ": two guests changed it at once; friend " .. d.from .. "'s stands")
        return
    end
    if d then d.from, d.from_t = from, os.clock() apply(d, m) else W.pending[id] = m end
end

re.on_frame(function()
    if coop8_world_gen ~= GEN then return end
    local ok, err = pcall(poll, os.clock())
    if not ok then log("poll error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
