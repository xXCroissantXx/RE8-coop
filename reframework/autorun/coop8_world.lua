-- coop8_world.lua: village-coop, shared doors (more of the world to come). Design from Molded Together's
-- coop_world.lua (RE7): a door one player opens or shuts does the same in the friend's game.
-- RE8 facts (NOTES.md, 2026-11-27):
--   * Doors are app.DoorBehavior components. They don't move, so "<object name>@<x>,<y>,<z>" is the same id on
--     both PCs. Fields: DoorState (a hash: 474011919 shut, 2329368004 -> 171654102 ajar, 887278378 -> 3232296810
--     open, 3360157036 while it shuts), IsOpenFront, NowAngle, DestAngle; IsLocked().
--   * ChangeStateUpdate(state, front, 0) puts a door in a state and writing DestAngle gives it its target; the
--     door then moves itself (bot test: the hinge ended at the same angle in both games, 20 then 90 degrees).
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

coop8_world = { doors = {}, pending = {}, sent = 0, applied = 0 }
local W = coop8_world

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(arr.get_elements, arr) or nil
end
local function read(c)
    return { state = safe(c.get_field, c, "DoorState"), front = safe(c.get_field, c, "IsOpenFront") == true,
        angle = safe(c.get_field, c, "NowAngle") or 0, dest = safe(c.get_field, c, "DestAngle") or 0,
        locked = safe(c.call, c, "IsLocked") == true }
end

local CLOSED = 474011919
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
    if cur.state ~= m.state or cur.front ~= m.front then pcall(d.c.call, d.c, "ChangeStateUpdate", m.state, m.front, 0) end
    pcall(d.c.set_field, d.c, "NowAngle", m.angle + 0.0)
    pcall(d.c.set_field, d.c, "DestAngle", m.dest + 0.0)
    W.applied = W.applied + 1
    if cur.state ~= m.state then log(string.format("door %s: %s -> %s (friend's), angle %.0f", d.id, tostring(cur.state), tostring(m.state), m.dest)) end
end

-- The doors loaded right now, each confirmed against the scene (by address). False when the scene can't be read.
local door_ids, ids_t, valid_t, valid_ok = {}, -100, -1, false
local function validate(now)
    if now - valid_t < 0.002 then return valid_ok end
    valid_t, valid_ok = now, false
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
            if id then live[id] = { c = c, a = a } end
        end
    end
    for id, d in pairs(W.doors) do
        if not live[id] or live[id].a ~= d.a then W.doors[id] = nil end
    end
    for id, l in pairs(live) do
        local d = W.doors[id]
        if d then d.c = l.c
        else
            d = { id = id, c = l.c, a = l.a, last = read(l.c), sent_t = 0 }
            W.doors[id] = d
            local m = W.pending[id]       -- the friend moved this door before it was loaded here
            if m then W.pending[id] = nil apply(d, m) end
            if W.pending_unlock and W.pending_unlock[id] then
                W.pending_unlock[id] = nil
                if read(d.c).locked then pcall(d.c.call, d.c, "SetInnerLock", false, false, false) end
            end
        end
    end
    valid_ok = true
    return true
end

local poll_t = 0
local function poll(now)
    if now - poll_t < POLL_EVERY then return end
    poll_t = now
    if not validate(now) then return end
    for id, d in pairs(W.doors) do
        local cur = read(d.c)
        if d.applying then
            if now - d.applying > APPLY_GUARD then d.applying = nil end
            d.last = cur                    -- what the friend's change did here is the new baseline
        else
            local l = d.last
            local changed = cur.state ~= l.state or cur.front ~= l.front or cur.locked ~= l.locked
                or math.abs(cur.dest - l.dest) >= ANGLE_STEP
            if changed and now - d.sent_t >= SEND_EVERY and cur.state then
                d.sent_t = now
                d.last = cur
                if coop8_send_event then
                    coop8_send_event(string.format("door %s %d %d %.1f %.1f %d", id, cur.state, cur.front and 1 or 0, cur.angle, cur.dest, cur.locked and 1 or 0))
                    W.sent = W.sent + 1
                end
            end
        end
    end
end

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_world_gen ~= GEN then return nil end
    local out = {}
    for id, d in pairs(W.doors) do
        local cur = read(d.c)
        if cur.state and cur.state ~= 474011919 then
            out[#out + 1] = string.format("door %s %d %d %.1f %.1f %d", id, cur.state, cur.front and 1 or 0, cur.angle, cur.dest, cur.locked and 1 or 0)
        elseif not cur.locked and safe(d.c.call, d.c, "IsInnerLockDoor") == true then
            out[#out + 1] = "doorunlock " .. id
        end
    end
    return out
end

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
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
    if d and os.clock() - (d.sent_t or 0) < 2.0 and coop8_enemies_is_host and coop8_enemies_is_host() then
        log("door " .. id .. ": changed in both games at once; this game is the host and keeps its own")
        return
    end
    if d then apply(d, m) else W.pending[id] = m end
end

re.on_frame(function()
    if coop8_world_gen ~= GEN then return end
    local ok, err = pcall(poll, os.clock())
    if not ok then log("poll error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
