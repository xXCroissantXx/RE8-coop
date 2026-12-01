-- t_puppet_pose.lua (dev test, follower side): a held enemy's pose ("ep" lines from the game that runs it: a lycan's
-- grab, whose clip this game can't play) is put on our copy of it, smoothly (owner 2026-12-01: "the animations for the
-- other person being grabbed appear jittery"). Needs an enemy the friend's game runs (a puppet here): PP_ID, else any.
-- For PP_SECS s (3) the snapshot handlers get an "ep" line for it every 1/15 s, as from the friend's game (with the
-- friend's clock when this game knows it): its own pose at the start, then the same with the Head turned 40 degrees
-- about its X axis, by turns; the last 0.3 s turned only. Read after drawing, each frame: the Head's angle from the start.
-- The turned pose also moves the offset joint (Null_Offset) 0.5 m down.
-- PASS: >= 60 frames; >= 30% of them in between (5-35 degrees: blended, not stepped); >= 90% within 45 degrees (the
-- fed pose, not the copy's own clip); its layer 0 not switched to the runner's clips meanwhile; let go (more than 15
-- degrees off the turn) within 0.6 s of the last line; and 1 s after, the offset joint back where it was before.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local J, fmt = coop8_enemies_ep_joints, coop8_enemies_ep_line
if not (J and fmt) then return "FAIL coop8_enemies_ep_joints / coop8_enemies_ep_line missing" end
local id = PP_ID
if not id then for k in pairs(coop8_enemies.puppets) do id = k break end end
local pp = id and coop8_enemies.puppets[id]
if not pp then return "SKIP no enemy the friend's game runs here (PP_ID)" end
local go = pp.e.go
local tr = go:call("get_Transform")
local joints, head_i = {}, nil
for i, n in ipairs(J) do
    joints[i] = safe(tr.call, tr, "getJointByName", n) or false
    if n == "Head" then head_i = i end
end
if not (head_i and joints[head_i]) then return "SKIP " .. id .. " has no Head joint" end
local base = {}
for i = 1, 2 do
    local p = joints[i] and safe(joints[i].call, joints[i], "get_LocalPosition")
    base[#base + 1], base[#base + 2], base[#base + 3] = p and p.x or 0, p and p.y or 0, p and p.z or 0
end
local qb
for i, j in ipairs(joints) do
    local q = j and safe(j.call, j, "get_LocalRotation")
    if i == head_i then qb = q end
    base[#base + 1], base[#base + 2], base[#base + 3], base[#base + 4] = q and q.x or 0, q and q.y or 0, q and q.z or 0, q and q.w or 1
end
if not qb then return "SKIP couldn't read " .. id .. "'s Head rotation" end
local qt = qb * Quaternion.new(math.cos(math.rad(20)), math.sin(math.rad(20)), 0, 0)
local turned = {}
for i, x in ipairs(base) do turned[i] = x end
local k = 6 + (head_i - 1) * 4
turned[k + 1], turned[k + 2], turned[k + 3], turned[k + 4] = qt.x, qt.y, qt.z, qt.w
-- the offset joint 0.5 m down too: only events move it, the copy's own clips never put it back (owner 2026-12-01:
-- after a grab the lycan "would slide some times tposing in the ground": its hip at ground level, bot B)
turned[2] = base[2] - 0.5
local off_j = joints[1]
local off0 = off_j and safe(off_j.call, off_j, "get_LocalPosition")
local LB, LT = fmt(id, base), fmt(id, turned)
local function deg(q, r)
    local d = math.abs(q.x * r.x + q.y * r.y + q.z * r.z + q.w * r.w)
    return math.deg(2 * math.acos(math.min(1, d)))
end
local l0 = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion")):call("getLayer", 0)
local function clip() return tostring(safe(l0.call, l0, "get_MotionBankID")) .. "/" .. tostring(safe(l0.call, l0, "get_MotionID")) end
local SECS = PP_SECS or 3.0
local ME = { t0 = os.clock(), feed_t = -1, n = 0, frames = 0, between = 0, inside = 0, maxa = 0, start_clip = clip(), switched = 0, runner_clips = {} }
TPP = ME
re.on_frame(function()
    if TPP ~= ME or ME.result then return end
    local now = os.clock()
    local t = now - ME.t0
    local p = coop8_enemies.puppets[id]
    if not p or p.e.go ~= go then ME.result = "FAIL " .. id .. " stopped being followed after " .. string.format("%.1f s", t) return end
    local q = safe(joints[head_i].call, joints[head_i], "get_LocalRotation")
    if t < SECS then
        if t > 0.3 and q then
            local a = deg(q, qb)
            ME.frames = ME.frames + 1
            ME.maxa = math.max(ME.maxa, a)
            if a > 5 and a < 35 then ME.between = ME.between + 1 end
            if a < 45 then ME.inside = ME.inside + 1 end
            if clip() ~= ME.start_clip then ME.switched = ME.switched + 1 end
            if p.s then ME.runner_clips[math.floor(p.s[8]) .. "/" .. math.floor(p.s[9])] = true end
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
        local rc = {} for c in pairs(ME.runner_clips) do rc[#rc + 1] = c end
        -- the offset joint back where the copy had it before the hold
        local op = off_j and safe(off_j.call, off_j, "get_LocalPosition")
        local back = (not off0) or (op and math.abs(op.y - off0.y) < 0.05 and math.abs(op.x - off0.x) < 0.05 and math.abs(op.z - off0.z) < 0.05)
        local ok = ME.frames >= 60 and b >= 0.3 and inr >= 0.9 and ME.switched == 0 and ME.let_go ~= nil and ME.let_go <= 0.6 and back
        ME.result = (ok and "PASS" or "FAIL") .. string.format(" %s: %d frames, %.0f%% in between (5-35 deg, want >= 30%%: blended), %.0f%%"
            .. " within 45 deg (want >= 90%%), most %.0f deg; layer 0 switched in %d frames (was %s; the runner asked for %s); let go %s"
            .. " after the last line (want <= 0.6 s); the offset joint after: y %s (before %s, want within 0.05 m)", id, ME.frames, b * 100,
            inr * 100, ME.maxa, ME.switched, ME.start_clip, table.concat(rc, " "), ME.let_go and string.format("%.2f s", ME.let_go) or "never",
            op and string.format("%.3f", op.y) or "?", off0 and string.format("%.3f", off0.y) or "?")
    end
end)
return "running: feeding " .. id .. " a stepping pose for " .. SECS .. " s"
