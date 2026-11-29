-- dev only: can the bot WALK through the crest gate? The bot is put 3 m in front of it and walks (the game's own
-- walking, bot_walk.lua's W.target; no warp when stuck) toward a point 5 m behind it for GW_SECS s (default 12).
-- GW.result: how far past the gate's plane it got (> 0.5 m = through), and where it stood.
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local tr = gate:call("get_Transform")
local g = tr:call("get_Position")
local f = tr:call("get_Rotation") * Vector3f.new(0, 0, 1)
local W = _G.BOT_WALK
if not W or not _G.BOT_WALK_TICK then return "FAIL setup: bot_walk.lua not loaded" end
B.warp(g.x + 3 * f.x, g.y, g.z + 3 * f.z)
local ME = { t0 = os.clock(), best = -99 }
GW = ME
re.on_frame(function()
    if GW ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if t > 1.0 and not ME.started then
        ME.started = true
        W.target = { px = g.x - 5 * f.x, py = g.y - 0.7, pz = g.z - 5 * f.z }
        W.no_stuck = true
        W.follow2 = true
    end
    local p = B.player():call("get_Transform"):call("get_Position")
    local past = -((p.x - g.x) * f.x + (p.z - g.z) * f.z)        -- metres beyond the gate's plane (the back side)
    if past > ME.best then ME.best = past end
    if t > (GW_SECS or 12) then
        W.follow2, W.target, W.no_stuck = false, nil, nil
        ME.result = string.format("%s: got %.1f m past the gate's plane (want > 0.5); stands at %.1f %.1f %.1f; walker %s",
            ME.best > 0.5 and "THROUGH" or "BLOCKED", ME.best, p.x, p.y, p.z, tostring(W.state))
    end
end)
return "walking at the gate for " .. tostring(GW_SECS or 12) .. " s"
