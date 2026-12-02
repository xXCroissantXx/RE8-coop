-- bot_walk.lua (bot harness, dev only): the bot WALKS after its friend (the owner), with the game's own walking.
-- How (traced 2026-11-27 in copy B, NOTES.md): the player's app.Input.InputUpdater is asked
--   isRequested(2111799194 "Walk")  -> answered true while walking
--   getStickForce(3545091776)       -> answered BOT_WALK.force
-- and the player walks where its camera looks (the stick angle, getStickDirection, didn't change the direction),
-- so the bot's camera (PlayerCameraTPS.set_cameraRotation) is turned toward the friend every frame.
-- isRequested(847302998 "Run") is answered true when far, to jog (BOT_WALK.force_run true / false: always / never;
-- the bot's "Walk" alone is a slow walk, about 0.4 m/s).
-- Fallback: more than WARP_FAR m away, a different floor, or no progress for STUCK_S s -> warp behind the friend.
-- Not while a scene runs here. Off: BOT_WALK.follow2 = false.
_G.BOT_WALK = _G.BOT_WALK or {}
local W = _G.BOT_WALK
W.on, W.force, W.dir, W.hits, W.run = false, 0, 0, W.hits or 0, false
W.follow = false      -- (the first version's frame loop reads this one: kept off)
if W.follow2 == nil then W.follow2 = true end
W.warps = W.warps or 0
W.state = "idle"
local NEAR, START, RUN_FAR, WARP_FAR, UP_DOWN, STUCK_S = 2.2, 3.2, 7.0, 30.0, 3.0, 4.0
local ID_WALK, ID_FORCE, ID_RUN = 2111799194, 3545091776, 847302998

if not _G.BOT_WALK2_HOOKED then
    _G.BOT_WALK2_HOOKED = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    local req_ans, force_ans = nil, false
    sdk.hook(td:get_method("isRequested"), function(args)
        req_ans = nil
        if not _G.BOT_WALK.on then return end
        local id = sdk.to_int64(args[3]) & 0xFFFFFFFF
        if id == ID_WALK then req_ans = true elseif id == ID_RUN then req_ans = _G.BOT_WALK.run end
    end, function(r)
        if req_ans ~= nil then local a = req_ans req_ans = nil return sdk.to_ptr(a and 1 or 0) end
        return r
    end)
    sdk.hook(td:get_method("getStickForce"), function(args)
        force_ans = _G.BOT_WALK.on and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == ID_FORCE
    end, function(r)
        if force_ans then force_ans = false _G.BOT_WALK.hits = _G.BOT_WALK.hits + 1 return sdk.float_to_ptr(_G.BOT_WALK.force) end
        return r
    end)
end

local function updater()
    local go = B.player()
    if not go then return nil end
    for _, c in ipairs(go:call("get_Components"):get_elements()) do
        if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then return c end
    end
end
local function warp_behind(s, go)
    local fx, fz = 2 * (s.qx * s.qz + s.qw * s.qy), 1 - 2 * (s.qx * s.qx + s.qy * s.qy)
    local l = math.sqrt(fx * fx + fz * fz)
    if l < 0.01 then fx, fz, l = 0, 1, 1 end
    local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
    mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(s.px - fx / l * 2.0, s.py, s.pz - fz / l * 2.0), Quaternion.new(s.qw, s.qx, s.qy, s.qz))
    W.warps = W.warps + 1
end

local best, best_t = nil, 0
_G.BOT_WALK_TICK = function()
        local W = _G.BOT_WALK
        local ok, err = pcall(function()
            local now = os.clock()
            W.on = false
            if not W.follow2 then W.state = "off" return end
            local go = B.player()
            if go and _G.BOT_LADDER_RESTORE then pcall(_G.BOT_LADDER_RESTORE, now, go) end
            -- On a ladder (an event's motion jack drives layer 0) the game counts as "in an event", but the climb
            -- still needs the stick: keep pushing forward (the ladder's own controller turns that into up), never
            -- warp (warping off a ladder mid-climb left Ethan stuck in the ladder event: frozen, no gravity,
            -- MotionController external job 44, GameEventActionController status 6, 2026-11-27).
            local L0 = go and go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion")):call("getLayer", 0)
            if L0 and L0:call("get_Jacked") == true then
                -- going down a ladder: the stick points away from the ladder (the camera turned to the ladder's
                -- +Z, the side you climb from at the bottom); going up: toward it (the camera as it was)
                local P = _G.BOT_LADDER and _G.BOT_LADDER.plan
                if P and P.up == false and P.fx then
                    local th = math.atan(P.fx, P.fz)
                    pcall(function() updater():call("get_playerCamera"):call("set_cameraRotation", Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0)) end)
                end
                W.force, W.run, W.on, W.state = 1.0, false, true, "ladder"
                W.jacked_t = now
                return
            end
            -- Left an event without it letting go of the body (no jack, but the event-action controller still
            -- running and the external motion job still set) for 3 s: end it the game's way.
            local ga = go and go:call("getComponent(System.Type)", sdk.typeof("app.GameEventActionController"))
            if ga and (ga:get_field("_Status") or 0) ~= 0 and not (coop8_event_running and coop8_event_running(now)) then
                W.stuck_event_t = W.stuck_event_t or now
                if now - W.stuck_event_t > 3 then
                    pcall(function() go:call("getComponent(System.Type)", sdk.typeof("app.MotionController")):call("clearExternalJob") end)
                    pcall(ga.call, ga, "endForceTask")
                    pcall(ga.call, ga, "endEventActionTask")
                    W.stuck_event_t, W.unstuck = nil, (W.unstuck or 0) + 1
                end
            else W.stuck_event_t = nil end
            if coop8_event_running and coop8_event_running(now) then W.state = "scene" return end
            local s = W.target or (coop8_friend_pos and coop8_friend_pos(now))   -- W.target: a test point
            if not s or not go then W.state = "no friend" return end
            local p = go:call("get_Transform"):call("get_Position")
            local dx, dy, dz = s.px - p.x, s.py - p.y, s.pz - p.z
            local d = math.sqrt(dx * dx + dz * dz)
            -- The friend is up (or down) a ladder: walk to it and climb, instead of teleporting.
            if math.abs(dy) > 1.5 and BOT_LADDER_TICK and BOT_LADDER_TICK(now, go, p, s) then best = nil return end
            if (d > WARP_FAR or math.abs(dy) > UP_DOWN) and not W.no_stuck then warp_behind(s, go) W.state = "warped (far)" best = nil return end
            if d < NEAR or (W.state ~= "walk" and d < START) then W.state = "near" best = nil return end
            -- progress check: the best distance so far must improve within STUCK_S
            if best == nil or d < best - 0.3 then best, best_t = d, now
            elseif now - best_t > STUCK_S and not W.no_stuck then warp_behind(s, go) W.state = "warped (stuck)" best = nil return end
            -- turn the camera toward the friend
            local th = math.atan(dx, dz)          -- PlayerCameraTPS.cameraRotation looks along its +Z (measured)
            local cam = updater():call("get_playerCamera")
            cam:call("set_cameraRotation", Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0))
            if W.force_run ~= nil then W.run = W.force_run else W.run = d > RUN_FAR end
            W.force = 1.0
            W.on = true
            W.state = "walk"
        end)
        if not ok then W.state = "error: " .. tostring(err) end
end
if not _G.BOT_WALK3_FRAME then
    _G.BOT_WALK3_FRAME = true
    re.on_frame(function() if _G.BOT_WALK_TICK then _G.BOT_WALK_TICK() end end)
end
_G.BOT_FOLLOW = false     -- the old warp-only follower
return "bot walks after its friend"
