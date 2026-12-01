-- t_ghost_pose_smooth.lua (dev test, the friend's body): a streamed pose ("pose" lines, 15 a second: ladders, a
-- lycan's grab) moves smoothly on the friend's body instead of stepping 15 times a second (owner 2026-12-01: "the
-- animations for the other person being grabbed appear jittery"). Needs the friend's body shown here.
-- For GS_SECS s (3) the snapshot handlers get a "pose" line every 1/15 s, as from the friend's game (with the friend's
-- clock when this game knows it): the body's pose at the start, then the same with the Head turned 40 degrees about
-- its X axis, by turns; the last 0.3 s turned only. Read after drawing, each frame: the Head's angle from the start.
-- PASS: >= 60 frames; >= 30% of them in between (5-35 degrees: blended, not stepped); >= 90% within 45 degrees (the
-- fed pose, not the body's own clip); let go (more than 15 degrees off the turn) within 0.6 s of the last line.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root, shown = coop8_ghost_body()
if not (root and shown) then return "SKIP the friend's body isn't shown here" end
local J = coop8_ghost_pose_joints or { "Hip", "Spine_0", "Spine_1", "Spine_2", "Neck_0", "Neck_1", "Head",
    "L_Shoulder", "L_UpperArm", "L_Forearm", "L_Hand", "R_Shoulder", "R_UpperArm", "R_Forearm", "R_Hand",
    "L_Thigh", "L_Shin", "L_Foot", "L_Toe", "R_Thigh", "R_Shin", "R_Foot", "R_Toe",
    "L_Palm", "L_Thumb1", "L_Thumb2", "L_Thumb3", "L_IndexF1", "L_IndexF2", "L_IndexF3", "L_MiddleF1",
    "L_MiddleF2", "L_MiddleF3", "L_RingF1", "L_RingF2", "L_RingF3", "L_PinkyF1", "L_PinkyF2", "L_PinkyF3",
    "R_Palm", "R_Thumb1", "R_Thumb2", "R_Thumb3", "R_IndexF1", "R_IndexF2", "R_IndexF3", "R_MiddleF1",
    "R_MiddleF2", "R_MiddleF3", "R_RingF1", "R_RingF2", "R_RingF3", "R_PinkyF1", "R_PinkyF2", "R_PinkyF3" }
local tr = root:call("get_Transform")
local joints, head_i = {}, nil
for i, n in ipairs(J) do
    joints[i] = safe(tr.call, tr, "getJointByName", n) or false
    if n == "Head" then head_i = i end
end
if not (head_i and joints[head_i]) then return "SKIP the friend's body has no Head joint" end
local hp = joints[1] and safe(joints[1].call, joints[1], "get_LocalPosition")
local base, turned = { hp and hp.x or 0, hp and hp.y or 0, hp and hp.z or 0 }, nil
local qb
for i, j in ipairs(joints) do
    local q = j and safe(j.call, j, "get_LocalRotation")
    if i == head_i then qb = q end
    base[#base + 1], base[#base + 2], base[#base + 3], base[#base + 4] = q and q.x or 0, q and q.y or 0, q and q.z or 0, q and q.w or 1
end
if not qb then return "SKIP couldn't read the body's Head" end
local qt = qb * Quaternion.new(math.cos(math.rad(20)), math.sin(math.rad(20)), 0, 0)
turned = {}
for i, x in ipairs(base) do turned[i] = x end
local k = 3 + (head_i - 1) * 4
turned[k + 1], turned[k + 2], turned[k + 3], turned[k + 4] = qt.x, qt.y, qt.z, qt.w
local function line(v)
    local p = {}
    for i, x in ipairs(v) do p[i] = string.format(i <= 3 and "%.3f" or "%.4f", x) end
    return "pose " .. table.concat(p, " ")
end
local LB, LT = line(base), line(turned)
local function deg(q, r)
    local d = math.abs(q.x * r.x + q.y * r.y + q.z * r.z + q.w * r.w)
    return math.deg(2 * math.acos(math.min(1, d)))
end
local SECS = GS_SECS or 3.0
local ME = { t0 = os.clock(), feed_t = -1, n = 0, frames = 0, between = 0, inside = 0, maxa = 0 }
TGS = ME
re.on_frame(function()
    if TGS ~= ME or ME.result then return end
    local now = os.clock()
    local t = now - ME.t0
    local q = safe(joints[head_i].call, joints[head_i], "get_LocalRotation")
    if t < SECS then
        if t > 0.3 and q then
            local a = deg(q, qb)
            ME.frames = ME.frames + 1
            ME.maxa = math.max(ME.maxa, a)
            if a > 5 and a < 35 then ME.between = ME.between + 1 end
            if a < 45 then ME.inside = ME.inside + 1 end
        end
        if now - ME.feed_t >= 1 / 15 then
            ME.feed_t = now
            ME.n = ME.n + 1
            local fnow = coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or now
            local l = (t > SECS - 0.3 or ME.n % 2 == 0) and LT or LB
            for _, h in ipairs(coop8_snapshot_handlers or {}) do pcall(h, { l }, fnow, now) end
        end
        return
    end
    ME.stop_t = ME.stop_t or now
    if not ME.let_go and q and deg(q, qt) > 15 then ME.let_go = now - ME.stop_t end
    if now - ME.stop_t > 1.0 then
        local b = ME.frames > 0 and ME.between / ME.frames or 0
        local inr = ME.frames > 0 and ME.inside / ME.frames or 0
        local ok = ME.frames >= 60 and b >= 0.3 and inr >= 0.9 and ME.let_go ~= nil and ME.let_go <= 0.6
        ME.result = (ok and "PASS" or "FAIL") .. string.format(" %d frames: %.0f%% in between (5-35 deg, want >= 30%%: blended), %.0f%% within 45 deg"
            .. " of the start (want >= 90%%), most %.0f deg; let go %s after the last line (want <= 0.6 s)", ME.frames, b * 100, inr * 100,
            ME.maxa, ME.let_go and string.format("%.2f s", ME.let_go) or "never")
    end
end)
return "running: feeding the friend's body a stepping pose for " .. SECS .. " s"
