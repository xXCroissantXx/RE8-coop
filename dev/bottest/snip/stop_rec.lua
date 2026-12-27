-- stop_rec.lua (dev probe for stop_probe.py): this copy's player walks or sprints on one heading for STOP_HOLD s without keys (the walk
-- hooks of bot_walk.lua), lets go, and every frame is kept: STOP.rows = "t,held,x,z,bank,motion,frame,end,speed,lx,lz,rx,rz,ly,ry;...".
STOP = { rows = {}, t0 = os.clock(), hold = STOP_HOLD or 2.5, secs = (STOP_HOLD or 2.5) + 3.5, on = true, clips = {} }
local W, S = BOT_WALK, STOP
W.follow2 = false
local go = B.player()
local tr = go:call("get_Transform")
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local th = math.rad(STOP_HEADING or 0)
local u
for _, c in ipairs(go:call("get_Components"):get_elements()) do if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = c end end
local L, R = tr:call("getJointByName", "L_Foot"), tr:call("getJointByName", "R_Foot")
S.feet = tostring(L ~= nil and R ~= nil)
S.tps = u:get_type_definition():get_full_name():find("FPS") == nil      -- (third person's camera must be set every frame; first person's: _lookat.lua, by stop_probe.py)
if not STOP_HOOKED then
    STOP_HOOKED = true
    re.on_pre_application_entry("UpdateBehavior", function() if STOP and STOP.tick then pcall(STOP.tick) end end)
    re.on_frame(function() if STOP and STOP.look then local ok, e = pcall(STOP.look) if not ok then STOP.err = tostring(e) end end end)
end
S.tick = function()
    local t = os.clock() - S.t0
    if t > S.secs then W.on = false S.tick = nil return end
    if S.tps then u:call("get_playerCamera"):call("set_cameraRotation", Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0)) end
    local held = t > 0.5 and t < 0.5 + S.hold
    W.on, W.force, W.run, W.state = held, held and 1.0 or 0, held and STOP_RUN ~= false, "probe"
    if STOP_WALK_ON and not held and t > 0.5 and t < S.secs - 1.5 then W.on, W.force, W.run = true, 1.0, false end      -- (only the run is let go: it walks on)
    S.held = held
end
S.look = function()
    local t = os.clock() - S.t0
    if t > S.secs then S.look = nil S.done = true W.on = false return end
    local p, l = tr:call("get_Position"), mo:call("getLayer", 0)
    local n = l:call("get_HighestWeightMotionNode")
    local b, m = n and n:call("get_MotionBankID") or -1, n and n:call("get_MotionID") or -1
    if n and not S.clips[b .. ":" .. m] then S.clips[b .. ":" .. m] = tostring(n:call("get_MotionName")) end
    local lp, rp = L and L:call("get_Position") or p, R and R:call("get_Position") or p
    S.rows[#S.rows + 1] = string.format("%.4f,%d,%.4f,%.4f,%d,%d,%.1f,%.1f,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f", t, S.held and 1 or 0, p.x, p.z, b, m,
        l:call("get_Frame") or -1, l:call("get_EndFrame") or -1, l:call("get_Speed") or -1, lp.x, lp.z, rp.x, rp.z, lp.y - p.y, rp.y - p.y)
end
return "recording, feet " .. S.feet
