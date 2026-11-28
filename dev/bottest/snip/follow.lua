-- follow.lua (bot harness, dev only): the bot stays next to its friend (the owner playing the other copy).
-- Every half second: if the friend's last sample (coop8_friend_pos, from the link) is more than FOLLOW_FAR metres
-- away, the bot is warped FOLLOW_BEHIND metres behind them, facing the same way. Not while a scene runs here.
-- Turn off with _G.BOT_FOLLOW = false.
_G.BOT_FOLLOW = true
_G.BOT_FOLLOW_WARPS = _G.BOT_FOLLOW_WARPS or 0
local FOLLOW_FAR, FOLLOW_BEHIND = 4.0, 2.0
if not _G.BOT_FOLLOW_HOOKED then
    _G.BOT_FOLLOW_HOOKED = true
    local t = 0
    re.on_frame(function()
        if not _G.BOT_FOLLOW then return end
        local now = os.clock()
        if now - t < 0.5 then return end
        t = now
        pcall(function()
            if coop8_event_running and coop8_event_running(now) then return end
            local s = coop8_friend_pos and coop8_friend_pos(now)
            local go = B.player()
            if not s or not go then return end
            local p = go:call("get_Transform"):call("get_Position")
            local dx, dy, dz = s.px - p.x, s.py - p.y, s.pz - p.z
            if dx * dx + dy * dy + dz * dz < FOLLOW_FAR * FOLLOW_FAR then return end
            -- the friend's forward from their rotation (z axis of the quaternion)
            local qx, qy, qz, qw = s.qx, s.qy, s.qz, s.qw
            local fx, fz = 2 * (qx * qz + qw * qy), 1 - 2 * (qx * qx + qy * qy)
            local l = math.sqrt(fx * fx + fz * fz)
            if l < 0.01 then fx, fz, l = 0, 1, 1 end
            fx, fz = fx / l, fz / l
            local q = Quaternion.new(qw, qx, qy, qz)
            local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
            mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(s.px - fx * FOLLOW_BEHIND, s.py, s.pz - fz * FOLLOW_BEHIND), q)
            _G.BOT_FOLLOW_WARPS = _G.BOT_FOLLOW_WARPS + 1
        end)
    end)
end
return "following (warps so far " .. _G.BOT_FOLLOW_WARPS .. ")"
