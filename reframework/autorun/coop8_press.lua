-- coop8_press.lua: village-coop, players can't walk through each other (v0.6.4).
-- Owner 2026-12-23: "can we get player collision with exceptions where collision would cause failure like when you have to get in the corner
-- to cut the cuffs off ... when collision is on the hide layer body feature can be off".
-- Each game holds its own player at arm's length (APART) from the friend's body as drawn, the way the game parts its characters
-- (app.ProcPress: the player's place moved a little each frame, before the controller's own step, whose walls and floors still count).
-- So nobody is ever moved by the other's game. Off where it could get in the way: scenes, scripted moves and grabs (either player's), a story
-- prop in hand (the handcuffs), somebody down or crouched (crawl spaces, a revive), the mechs and the boat. And for everything nobody thought of:
-- pressed together for HOLD_FOR s (a friend standing in a doorway, a corner with no way out), it lets go until the two are apart again.
-- While it holds, the body isn't hidden for being too close (coop8_ghost.lua asks coop8_press_holds).
-- Pure:
--   coop8_press_push(s, me, friend, dt, side) -> dx, dz for our player now, or nil. s: the pair's record; s.through: let go;
--     side: 1 in one of the two games, -1 in the other (which way out of one and the same spot)
--   coop8_press_off(c)                      -> why it's off now, or nil
local GEN = (coop8_press_gen or 0) + 1
coop8_press_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_press] " .. tostring(msg)) end end

local APART, FLOOR, HOLD_FOR, EASE, SLACK, CLEAR = 0.6, 1.5, 2.0, 2.0, 0.02, 0.2     -- m, m, s, m/s, m, m
function coop8_press_push(s, me, f, dt, side)
    local dx, dz = me.x - f.x, me.z - f.z
    local d = math.sqrt(dx * dx + dz * dz)
    -- how much nearer our own steps brought us (the friend's body moving in isn't us: counted, two on one spot chased each other)
    local came = s.x and math.max(0, math.sqrt((s.x - f.x) ^ 2 + (s.z - f.z) ^ 2) - d) or 0
    s.x, s.z = me.x, me.z
    if d >= APART or math.abs(me.y - f.y) > FLOOR then
        if d >= APART + CLEAR or math.abs(me.y - f.y) > FLOOR then s.through = false end
        s.t = d < APART + SLACK and s.t or 0
        return nil
    end
    if s.through then return nil end
    s.t = (s.t or 0) + dt
    if s.t > HOLD_FOR then s.through = true return nil end
    local from = d
    if d < 0.05 then dx, dz, d = side or 1, 0, 1 end
    -- as fast as we came (nobody walks in), and gently out of what is already inside
    local move = math.min(APART - from, came + EASE * dt)
    dx, dz = dx / d * move, dz / d * move
    s.x, s.z = me.x + dx, me.z + dz
    return dx, dz
end
local WHY = { "menu", "scene", "event", "held", "friend_scene", "friend_held", "down", "friend_down", "crouch", "friend_crouch", "prop", "friend_prop",
    "riding", "friend_riding", "tight" }
function coop8_press_off(c)
    if not c.on then return "setting" end
    for _, k in ipairs(WHY) do if c[k] then return k end end
    return nil
end

coop8_press = { s = {}, off = nil, pushed = 0 }
local M = coop8_press
if coop8_slot_swaps then
    coop8_slot_data.press = {}
    coop8_slot_swaps.press = function(from, to)
        local all = coop8_slot_data.press
        all[from] = M.s
        M.s = all[to] or {}
    end
    coop8_slot_drops.press = function() M.s = {} end
end
-- does it hold between our player and this friend now (their body is then never "too close to see")
function coop8_press_holds()
    return coop8_press_gen == GEN and M.off == nil and coop8_press_collide ~= false and M.s.off == nil and M.s.through ~= true
end
local function player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
-- what our own player is doing (looked at 10 times a second; per friend: friend_state)
local own, own_t = {}, -100
local function own_state(me, now)
    if now - own_t < 0.1 and now >= own_t then return own end
    own_t = now
    -- (the bag or the pause menu open: our body stands still, and no wall would stop a push)
    local gm = sdk.get_managed_singleton("app.GUIManager")
    local menu = gm ~= nil and safe(gm.call, gm, "isExclusiveMode") == true
    local mo = safe(me.call, me, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and safe(mo.call, mo, "getLayer", 0)
    own = { on = coop8_press_collide ~= false, menu = menu,
        event = coop8_event_running and coop8_event_running(now) or false,
        held = l ~= nil and safe(l.call, l, "get_Jacked") == true,
        down = coop8_revive ~= nil and coop8_revive.downed == true,
        crouch = coop8_ghost_crouching ~= nil and coop8_ghost_crouching(me) == true,
        prop = coop8_weapons_holding_prop ~= nil and coop8_weapons_holding_prop() == true,
        riding = coop8_mech ~= nil and (coop8_mech.riding == true or coop8_mech.boat == true) }
    return own
end
local function friend_state(c)
    local b = coop8_ghost_body_state and coop8_ghost_body_state() or {}
    c.friend_held = b.held == true
    c.friend_crouch = b.stance == "crouch" or b.stance == "crouchwalk"
    c.friend_down = coop8_revive ~= nil and coop8_revive.friend_down == true
    c.friend_prop = coop8_weapons_friend_prop ~= nil and coop8_weapons_friend_prop() == true
    c.friend_riding = coop8_mech ~= nil and coop8_mech.F ~= nil and coop8_mech.F.on == true
    return c
end
local last_t = nil
local function step()
    local now = os.clock()
    local dt = last_t and math.min(math.max(now - last_t, 0), 0.1) or 0
    last_t = now
    if dt <= 0 or not (coop8_ghost_where and coop8_each_friend) then return end
    if coop8_in_play and not coop8_in_play() then return end
    local me = player()
    if not me then return end
    local c = own_state(me, now)
    M.off = coop8_press_off({ on = c.on, event = c.event, held = c.held, down = c.down, crouch = c.crouch, prop = c.prop, riding = c.riding, menu = c.menu })
    if M.off then return end
    local tr = me:call("get_Transform")
    coop8_each_friend(function()
        local f = coop8_ghost_where()
        local s = M.s
        if not f then s.x, s.t = nil, 0 return end
        local p = tr:call("get_Position")
        if (p.x - f.x) ^ 2 + (p.z - f.z) ^ 2 > 4 then s.x, s.t, s.off, s.through = nil, 0, nil, false return end
        s.off = coop8_press_off(friend_state({ on = true }))
        if s.off then s.x, s.t = nil, 0 return end
        local dx, dz = coop8_press_push(s, p, f, dt, coop8_wins_over ~= nil and coop8_wins_over(coop8_slot) and 1 or -1)
        if s.through and not s.said then log("pressed together too long: let go until apart") end
        s.said = s.through
        if dx then
            tr:call("set_Position", Vector3f.new(p.x + dx, p.y, p.z + dz))
            M.pushed = M.pushed + 1
        end
    end)
end
re.on_pre_application_entry("LateUpdateBehavior", function()
    if coop8_press_gen ~= GEN then return end
    local ok, e = pcall(step)
    if not ok and (not coop8_err_new or coop8_err_new("press", e)) then log("error: " .. tostring(e)) end
end)
log("loaded (generation " .. GEN .. ")")
