-- t_pose_even.lua (dev test, the friend's body shown here): a streamed pose (closets, crawling under the wire, ladders,
-- a lycan's grab) moves on the friend's body by the game's own frame time, as the body itself does since v0.5.7
-- (placed by coop8_frame_clock). It was put on by os.clock() read just before the drawing - a moment of the frame that
-- wanders, in 1 ms steps - and stepped 0.87-1.14 of the frame's time (bot A, 2026-12-02).
-- For PE_SECS s (5) the snapshot handlers get a "pose" line every 1/20 s of the friend's clock, as from the friend's
-- game: the body's pose at the start, with Spine_1 turned about its X axis at PE_W rad/s of the friend's clock.
-- Read after drawing, each frame: Spine_1's turn; its step over PE_W x the frame's time (via.Application ElapsedSecond).
-- Once the pose has taken over, the game stalls here every 0.6 s (a spin in re.on_frame, 70 ms and 0.25 s in turn): the
-- pose goes on with the world while the game makes the time up (v0.5.8: by the frame clock, put on the wall at a
-- stall, it went on by the stall in one frame, then at half the world's speed; t_draw_clock_step).
-- PASS: >= 150 frames measured, the steps' 10th and 90th percentiles within 0.95-1.05, at most 2% outside 0.9-1.1.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root, shown = coop8_ghost_body()
if not (root and shown) then return "SKIP the friend's body isn't shown here" end
if not (coop8_ghost_friend_clock and coop8_frame_clock and coop8_ghost_pose_active and coop8_ghost_pose_joints) then
    return "FAIL the ghost's clock / pose functions are missing"
end
if not coop8_ghost_friend_clock(coop8_frame_clock()) then return "SKIP no sample of the friend's yet (their clock unknown)" end
local J = coop8_ghost_pose_joints
local tr = root:call("get_Transform")
local joints, ti = {}, nil
for i, n in ipairs(J) do
    joints[i] = safe(tr.call, tr, "getJointByName", n) or false
    if n == "Spine_1" then ti = i end
end
if not (ti and joints[ti]) then return "SKIP the friend's body has no Spine_1 joint" end
local hp = joints[1] and safe(joints[1].call, joints[1], "get_LocalPosition")
local head = { string.format("%.4f %.4f %.4f", hp and hp.x or 0, hp and hp.y or 0, hp and hp.z or 0) }
local tail, qb = {}, nil
for i, j in ipairs(joints) do
    local q = j and safe(j.call, j, "get_LocalRotation")
    if i == ti then qb = q
    else
        local s = q and string.format("%.7f %.7f %.7f %.7f", q.x, q.y, q.z, q.w) or "0 0 0 0"
        if i < ti then head[#head + 1] = s else tail[#tail + 1] = s end
    end
end
if not qb then return "SKIP couldn't read the body's Spine_1" end
local HEAD, TAIL = table.concat(head, " "), table.concat(tail, " ")
local W, SECS, GRID = PE_W or 0.5, PE_SECS or 5.0, 1 / 20
local T0 = coop8_ghost_friend_clock(coop8_frame_clock())
local function line(tt)
    local a = W * (tt - T0) - 1.2
    local q = qb * Quaternion.new(math.cos(a / 2), math.sin(a / 2), 0, 0)
    return "pose " .. HEAD .. string.format(" %.7f %.7f %.7f %.7f ", q.x, q.y, q.z, q.w) .. TAIL
end
-- Spine_1's turn from the start about its X axis (rad), and how far off that axis it is
local function turn(q)
    local pw, px, py, pz = qb.w, -qb.x, -qb.y, -qb.z
    local w = pw * q.w - px * q.x - py * q.y - pz * q.z
    local x = pw * q.x + px * q.w + py * q.z - pz * q.y
    local y = pw * q.y - px * q.z + py * q.w + pz * q.x
    local z = pw * q.z + px * q.y - py * q.x + pz * q.w
    if w < 0 then w, x, y, z = -w, -x, -y, -z end
    return 2 * math.atan(x, w), math.sqrt(y * y + z * z)
end
local APP_TD, APP = sdk.find_type_definition("via.Application"), sdk.get_native_singleton("via.Application")
local function app(m) local ok, v = pcall(sdk.call_native_func, APP, APP_TD, m) if ok then return tonumber(v) end return nil end
local ME = { t0 = os.clock(), next_t = math.floor((T0 - 0.3) / GRID) * GRID, r = {}, off = 0, prev = nil, stalls = 0 }
TPE = ME
re.on_frame(function()
    if TPE ~= ME or ME.result then return end
    local now = os.clock()
    if now - ME.t0 < SECS then
        local fnow = coop8_ghost_friend_clock(coop8_frame_clock())
        if fnow then
            while ME.next_t <= fnow do
                local l = line(ME.next_t)
                for _, h in ipairs(coop8_snapshot_handlers or {}) do pcall(h, { l }, ME.next_t, coop8_frame_clock()) end
                ME.next_t = ME.next_t + GRID
            end
        end
        local q = safe(joints[ti].call, joints[ti], "get_LocalRotation")
        local n, el = app("get_FrameCount()"), app("get_ElapsedSecond()")
        local active = coop8_ghost_pose_active()
        if active and not ME.active_t then ME.active_t = now end
        if q and n and el and active and now - ME.active_t > 0.2 then
            local a, off = turn(q)
            if off > 0.01 then ME.off = ME.off + 1
            else
                local p = ME.prev
                if p and n == p.n + 1 and el > 0 then ME.r[#ME.r + 1] = (a - p.a) / (W * el) end
                ME.prev = { n = n, a = a }
            end
            ME.next_stall = ME.next_stall or now + 0.6
            if now >= ME.next_stall then
                ME.stalls = ME.stalls + 1
                local s = (ME.stalls % 2 == 1) and 0.07 or 0.25
                while os.clock() - now < s do end
                ME.next_stall = os.clock() + 0.6
            end
        else ME.prev = nil end
        return
    end
    local r = ME.r
    table.sort(r)
    local function pct(p) return #r > 0 and r[math.max(1, math.floor(#r * p + 0.5))] or 0 end
    local p10, p50, p90 = pct(0.1), pct(0.5), pct(0.9)
    local out = 0
    for _, x in ipairs(r) do if x < 0.9 or x > 1.1 then out = out + 1 end end
    local ok = #r >= 150 and p10 >= 0.95 and p90 <= 1.05 and out <= 0.02 * #r
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" the pose's step over the frame's time, %d frames, %d stalls: p10 %.3f p50 %.3f"
        .. " p90 %.3f (want >= 150 frames, p10 >= 0.95, p90 <= 1.05), %d outside 0.9-1.1 (want <= 2%%), min %.3f max %.3f; %d frames"
        .. " off the turn's axis%s", #r, ME.stalls, p10, p50, p90, out, r[1] or 0, r[#r] or 0, ME.off,
        ME.active_t and "" or "; the pose never took over")
end)
return string.format("running: feeding the friend's body a turning pose for %.0f s (read TPE.result)", SECS)
