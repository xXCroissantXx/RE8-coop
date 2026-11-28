-- bot_ladder.lua (bot harness, dev only): the bot follows its friend up and down ladders. Needs bot_walk.lua.
-- Called by the walker when the friend is more than 1.5 m above or below. Returns true while it is steering.
-- Ladders (2026-11-27, NOTES.md): app.Ladder with fields UpStartColliderGameObject (bottom trigger),
-- DownStartColliderGameObject (top trigger); the ladder's +Z faces the side you climb from at the bottom. Walking
-- straight into the ladder from 1.6 m in front starts the climb (layer 0 Jacked); pushing forward climbs; the walker
-- (bot_walk.lua) keeps pushing while Jacked.
-- Plan: pick the ladder whose top (or bottom) is at the friend's height, walk to a point in front of its start,
-- then walk into it; after 4 s without the climb starting, back off and try again; after 3 tries give up (the
-- walker's teleport takes over). For the way down both sides of the top are tried (which one starts the climb
-- isn't known yet).
_G.BOT_LADDER = _G.BOT_LADDER or {}
local LD = _G.BOT_LADDER
LD.list, LD.list_t = LD.list, LD.list_t or -100
local APPROACH_D, AT_D, ENTER_S, TRIES = 1.6, 0.5, 4.0, 3

local function updater(go)
    for _, c in ipairs(go:call("get_Components"):get_elements()) do
        if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then return c end
    end
end
local function steer(go, tx, tz, p, force)
    local th = math.atan(tx - p.x, tz - p.z)
    updater(go):call("get_playerCamera"):call("set_cameraRotation", Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0))
    local W = _G.BOT_WALK
    W.force, W.run, W.on = force or 1.0, false, true
end
local function ladders(now)
    if LD.list and now - LD.list_t < 2 then return LD.list end
    LD.list_t, LD.list = now, {}
    for _, c in ipairs(B.find_all("app.Ladder")) do
        pcall(function()
            local up, dn = c:get_field("UpStartColliderGameObject"), c:get_field("DownStartColliderGameObject")
            if not (up and dn) then return end
            local b = up:call("get_Transform"):call("get_Position")
            local t = dn:call("get_Transform"):call("get_Position")
            local q = c:call("get_GameObject"):call("get_Transform"):call("get_Rotation")
            local fx, fz = 2 * (q.x * q.z + q.w * q.y), 1 - 2 * (q.x * q.x + q.y * q.y)
            LD.list[#LD.list + 1] = { id = c:get_address(), bx = b.x, by = b.y - 0.7, bz = b.z, tx = t.x, ty = t.y - 0.7, tz = t.z, fx = fx, fz = fz }
        end)
    end
    return LD.list
end

_G.BOT_LADDER_RESTORE = function(now, go)
    if LD.terrain_off_t and now - LD.terrain_off_t > 1.0 then
        pcall(function() updater(go):call("get_playerMovement"):set_field("<enableTerrainMoveCheck>k__BackingField", true) end)
        LD.terrain_off_t = nil
    end
end
_G.BOT_LADDER_TICK = function(now, go, p, s)
    local W = _G.BOT_WALK
    local up = s.py > p.y
    -- the ladder: going up, its bottom at our height and its top at the friend's; going down, the other way round
    local best, bd = nil, 30
    for _, l in ipairs(ladders(now)) do
        local from_y, to_y = up and l.by or l.ty, up and l.ty or l.by
        local ax, az = up and l.bx or l.tx, up and l.bz or l.tz
        local dist = math.sqrt((ax - p.x) ^ 2 + (az - p.z) ^ 2)
        if math.abs(from_y - p.y) < 1.5 and math.abs(to_y - s.py) < 2.0 and dist < bd then best, bd = l, dist end
    end
    if not best then LD.plan = nil return false end
    local P = LD.plan
    if not P or P.id ~= best.id or P.up ~= up then
        -- going down, start on the platform side: after climbing up the bot stood at (5.32,-40.51,146.22), on the
        -- ladder's -Z side of the top (ladder +Z (-0.50, 0.87)); the +Z side of the top is thin air (the first try
        -- walked off the edge and dropped, 2026-11-27). The other side is still tried if that one fails.
        P = { id = best.id, up = up, phase = "approach", tries = 0, side = up and 1 or -1, fx = best.fx, fz = best.fz }
        LD.plan = P
    end
    if P.tries >= TRIES * (up and 1 or 2) then W.state = "ladder: gave up" return false end
    local l = best
    -- Going down (measured 2026-11-27): walking toward the drop at the top always fired the ledge drop (Descend 404),
    -- at any speed and with the terrain check off. What starts the climb down is standing at the top edge (where a
    -- climb up ends: 5.32,-40.51,146.22, just on the platform side of the top trigger) and stepping back toward the
    -- platform: the bot became Jacked going down at once. So: walk to that edge spot, then step back.
    -- Climbing DOWN from the top couldn't be started from a script yet (walking toward the drop fires the ledge drop;
    -- stepping back, facing the platform, exact placement, the terrain check off: nothing, 2026-11-27). Until a real
    -- player's climb down has been recorded (owner, barn ladder), going down is left to the walker: it walks off the
    -- edge and the game plays its own drop (Descend 404, Landing 408). Set BOT_LADDER.try_down = true to test.
    if not up and not LD.try_down then LD.plan = nil return false end
    if not up then
        local ex, ez = l.tx - l.fx * 0.15, l.tz - l.fz * 0.15
        if P.phase == "approach" then
            local de = math.sqrt((ex - p.x) ^ 2 + (ez - p.z) ^ 2)
            -- the start only fires from right at the edge (0.35 m short, stepping back did nothing): get within
            -- 0.12 m, slowly; if no closer for 2 s, nudge the spot sideways
            P.best_de = math.min(P.best_de or 99, de)
            if de > 0.12 and not (P.near_t and now - P.near_t > 2) then
                if de <= P.best_de + 0.02 then P.near_t = nil elseif not P.near_t then P.near_t = now end
                steer(go, ex, ez, p, de < 1 and 0.25 or 0.5)
                W.state = "ladder: to the top edge"
                return true
            end
            P.phase, P.enter_t, P.near_t, P.best_de = "enter", now, nil, nil
            -- face the platform before stepping back (the start that worked began facing that way; arriving
            -- facing the drop and turning round in the step didn't start it): turn the body on the spot
            -- ...and set it down exactly where a climb up ends (0.26 m back from the top trigger, dropped from 0.2 m
            -- above the top floor): walked in, it stood 0.1 m higher on the sloped edge and stepping back never
            -- started the climb; dropped in there it did (bot-only shortcut: a move of under 0.3 m)
            pcall(function()
                local th = math.atan(-l.fx, -l.fz)
                local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
                mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(l.tx - l.fx * 0.26, l.ty + 0.2, l.tz - l.fz * 0.26),
                    Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0))
            end)
            P.enter_t = now + 0.6          -- let it land before the 2.5 s of stepping back count
        end
        steer(go, l.tx - l.fx * 3, l.tz - l.fz * 3, p, 0.5)
        W.state = "ladder: stepping back on"
        if now - P.enter_t > 2.5 then P.phase, P.tries = "approach", P.tries + 1 end
        return true
    end
    local sx, sz = up and l.bx or l.tx, up and l.bz or l.tz
    local side = up and 1 or P.side
    -- in front of the start (going up: on the ladder's +Z side, as measured; going down: one side, then the other)
    local ax, az = sx + l.fx * APPROACH_D * side, sz + l.fz * APPROACH_D * side
    if P.phase == "approach" then
        if math.sqrt((ax - p.x) ^ 2 + (az - p.z) ^ 2) > AT_D then
            steer(go, ax, az, p)
            W.state = "ladder: to the " .. (up and "bottom" or "top")
            return true
        end
        P.phase, P.enter_t = "enter", now
    end
    -- At the top the ledge drop (Descend 404) fired before the ladder at any speed (2026-11-27): its check is the
    -- movement's terrain check, switched off while the bot steps onto a ladder from the top (back on afterwards,
    -- bot_walk.lua's tick turns it on again whenever no ladder plan is stepping on).
    if not up then
        pcall(function()
            local mv = updater(go):call("get_playerMovement")
            mv:set_field("<enableTerrainMoveCheck>k__BackingField", false)
            LD.terrain_off_t = now
        end)
    end
    -- walk straight into it (slowly at the top: at full stick the ledge drop won over the ladder, 2026-11-27)
    steer(go, sx - l.fx * 3 * side, sz - l.fz * 3 * side, p, up and 1.0 or (LD.down_force or 0.35))
    W.state = "ladder: stepping on"
    if now - P.enter_t > ENTER_S then
        P.phase, P.tries = "approach", P.tries + 1
        if not up then P.side = -P.side end
    end
    return true
end
return "ladder following ready"
