-- pose_rec.lua (bot harness, dev only): records a body's pose every frame just before drawing (PrepareRendering,
-- registered after the mod's own callbacks, so it sees the pose the mod put on). Used by t_jack_smooth.py.
-- Set before loading:
--   POSE_REC_MODE = "self"   this game's player (its own clock)
--                 = "ghost"  the friend's body as this game draws it (with the friend's clock and the drawn moment)
--   POSE_REC_JOINTS = { "Hip", ... }   (the first joint's local position is recorded too)
--   POSE_REC_SECS = 60       stops by itself after this long
-- Rows (POSE_REC.rows), "|"-separated:
--   now | friend clock (-1) | drawn moment (-1) | pose stream on (1/0/-1) | layer-0 jacked (1/0) |
--   layer-0 bank:clip:the body's TargetBankType/layer-1 clip@its BlendRate#layer-0 frame |
--   root x y z qx qy qz qw | hip local x y z | qx qy qz qw for each joint (space-separated) |
--   the first joint's parent: local x y z qx qy qz qw | the first joint's world x y z (as the joint reports it)
-- Events (POSE_REC.ev): "now|text" for each of the friend's body events this game received (wpose, wjack, wlegs, wext)
local ME = { t0 = os.clock(), rows = {}, ev = {}, mode = POSE_REC_MODE or "self", joints = POSE_REC_JOINTS or { "Hip" },
    secs = POSE_REC_SECS or 60 }
POSE_REC = ME
local root, js, l0, l1, mo, hp_parent
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if POSE_REC ~= ME or ME.done or type(text) ~= "string" then return end
    local k = text:sub(1, 5)
    if k == "wpose" or k == "wjack" or k == "wlegs" or k == "wext " then
        ME.ev[#ME.ev + 1] = string.format("%.4f|%s", os.clock(), text)
    end
end
local function body()
    if ME.mode == "ghost" then
        local g, shown = coop8_ghost_body()
        if not shown then return nil end
        return g
    end
    return B.player()
end
local function f4(q) return string.format("%.5f %.5f %.5f %.5f", q.x, q.y, q.z, q.w) end
re.on_pre_application_entry("PrepareRendering", function()
    if POSE_REC ~= ME or ME.done then return end
    local now = os.clock()
    if now - ME.t0 > ME.secs or #ME.rows >= 20000 then ME.done = true return end
    pcall(function()
        local g = body()
        if not g then return end
        local tr = g:call("get_Transform")
        if g ~= root then
            root, js = g, {}
            for i, n in ipairs(ME.joints) do js[i] = tr:call("getJointByName", n) end
            mo = g:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
            l0 = mo and mo:call("getLayer", 0)
            l1 = mo and mo:call("getLayer", 1)
            hp_parent = js[1] and js[1]:call("get_Parent")
            ME.parent_name = hp_parent and hp_parent:call("get_Name")
        end
        local p, q = tr:call("get_Position"), tr:call("get_Rotation")
        local fn, rt, on = -1, -1, -1
        if ME.mode == "ghost" then
            fn = coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or -1
            local dc = coop8_draw_clock or coop8_frame_clock     -- (the moment the body is drawn at, v0.5.8)
            rt = coop8_ghost_render_time and coop8_ghost_render_time(dc and dc() or now) or -1
            on = (coop8_ghost_pose_active and coop8_ghost_pose_active()) and 1 or 0
        end
        local jacked = (l0 and l0:call("get_Jacked") == true) and 1 or 0
        local clip = l0 and (tostring(l0:call("get_MotionBankID")) .. ":" .. tostring(l0:call("get_MotionID"))) or "-"
        clip = clip .. ":" .. tostring(mo and mo:call("get_TargetBankType")) .. "/" ..
            (l1 and (tostring(l1:call("get_MotionID")) .. string.format("@%.2f", l1:call("get_BlendRate") or -1)) or "-") ..
            (l0 and string.format("#%.2f", l0:call("get_Frame") or -1) or "")
        local hp = js[1] and js[1]:call("get_LocalPosition")
        local parts = {}
        for i, j in ipairs(js) do
            local lq = j and j:call("get_LocalRotation")
            parts[i] = lq and f4(lq) or "0 0 0 0"
        end
        local pp = hp_parent and hp_parent:call("get_LocalPosition")
        local pq = hp_parent and hp_parent:call("get_LocalRotation")
        local hw = js[1] and js[1]:call("get_Position")
        ME.rows[#ME.rows + 1] = string.format("%.4f|%.4f|%.4f|%d|%d|%s|%.4f %.4f %.4f %s|%s|%s|%s|%s", now, fn, rt, on, jacked, clip,
            p.x, p.y, p.z, f4(q), hp and string.format("%.4f %.4f %.4f", hp.x, hp.y, hp.z) or "0 0 0", table.concat(parts, " "),
            (pp and pq) and string.format("%.4f %.4f %.4f %s", pp.x, pp.y, pp.z, f4(pq)) or "0 0 0 0 0 0 1",
            hw and string.format("%.4f %.4f %.4f", hw.x, hw.y, hw.z) or "0 0 0")
    end)
end)
return "recording " .. ME.mode .. " (" .. #ME.joints .. " joints)"
