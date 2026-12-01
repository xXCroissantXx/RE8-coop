-- t_puppet_layers_release.lua (dev test, follower side): an extra layer the runner's game stops (a lycan's roar on
-- layer 3, bank 1500) is let go on our copy, and its blend follows the runner's (owner 2026-12-01: after a grab the
-- lycan "would slide some times tposing in the ground": bot B's copies held layer 3 on 1500/50's last frame at full
-- blend - the roar ends crouched, hip at the root - long after the runner's roar was over: hip at -0.01 m instead of
-- 0.9; blend 0 put them back up). Needs an enemy the friend's game runs here (TL_ID, else any).
-- For 1 s every frame the snapshot handlers get that enemy's line as it last came with "L3:1500:50:<frame>:0.6:7:1"
-- added (the runner's layer 3 at blend 0.6, BlendMode 1 - additive, as a lycan's roar is: played as an override it
-- set the jaw and hips to the roar's own values, "their jaw gets stretched back" - and joint mask 7 - the upper body: a roar played with mask 0 on the copy
-- took the hips down with it, ToThirdHouse at -0.02 m against 0.82; frame 200-250), then lines without it; at 2 s
-- this game itself plays 1500/50 on the copy's layer 3 at full blend (bot B's game did, the copy's AI off).
-- PASS: in the first second (after 0.5 s) our copy's layer 3 plays 1500/50 at a blend within 0.1 of 0.6, mask 7, BlendMode 1,
-- within 25 frames of the runner's; within 0.5 s of the lines without it, its blend is at most 0.05; and this game's
-- own roar is at most 0.05 within 0.3 s.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local id = TL_ID
if not id then for k in pairs(coop8_enemies.puppets) do id = k break end end
local pp = id and coop8_enemies.puppets[id]
if not (pp and pp.s) then return "SKIP no enemy the friend's game runs here (TL_ID)" end
local go = pp.e.go
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local l3 = mo and safe(mo.call, mo, "getLayer", 3)
if not l3 then return "SKIP " .. id .. " has no layer 3" end
local function line(with_l3, frame)
    local s = coop8_enemies.puppets[id] and coop8_enemies.puppets[id].s
    if not s then return nil end
    local parts = { "e", id }
    for i = 1, 12 do parts[#parts + 1] = string.format(i <= 3 and "%.3f" or "%.4f", s[i] or 0) end
    local l = table.concat(parts, " ")
    if with_l3 then l = l .. string.format(" L3:1500:50:%.1f:0.60:7:1", frame) end
    return l
end
-- (layer 3 starts at full blend, as the stuck copies had it, so letting it go is something to see)
pcall(l3.call, l3, "set_BlendRate", 1.0)
local ME = { t0 = os.clock(), on_frames = 0, on_ok = 0, off_t = nil, worst_on = nil }
TLR = ME
re.on_frame(function()
    if TLR ~= ME or ME.result then return end
    local now = os.clock()
    local t = now - ME.t0
    local p = coop8_enemies.puppets[id]
    if not p or p.e.go ~= go then ME.result = "FAIL " .. id .. " stopped being followed" return end
    local with = t < 1.0
    -- (the runner's own layer 3 lines - its lycan roaring - would override ours: looked at before ours goes in; a
    -- SKIP if many)
    local xl3 = with and t > 0.5 and p.xl and p.xl[3]
    if xl3 and xl3[4] and math.abs(xl3[4] - 0.6) > 0.01 then ME.real = (ME.real or 0) + 1 end
    -- (the runner's frame: from 200 on, so our copy's own play from its first line would be far off it; climbing, never
    -- wrapping back - the copy plays its lines 0.15 s late, and a wrap would leave it on the old frame that long)
    local fed = 200 + math.min(t, 1.0) * 50
    local l = line(with, fed)
    -- (on the friend's clock, as the friend's lines come: a copy plays its lines back on that clock, see
    -- coop8_enemies_line_at)
    local fnow = coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or now
    if l then for _, h in ipairs(coop8_snapshot_handlers or {}) do pcall(h, { l }, fnow, now) end end
    local bank, mid = safe(l3.call, l3, "get_MotionBankID"), safe(l3.call, l3, "get_MotionID")
    local b = safe(l3.call, l3, "get_BlendRate") or -1
    if with then
        if t > 0.5 then
            ME.on_frames = ME.on_frames + 1
            local mask, fr = safe(l3.call, l3, "get_JointMaskID"), safe(l3.call, l3, "get_Frame") or -999
            local mode = safe(l3.call, l3, "get_BlendMode")
            if bank == 1500 and mid == 50 and math.abs(b - 0.6) < 0.1 and mask == 7 and mode == 1 and math.abs(fr - fed) <= 25 then ME.on_ok = ME.on_ok + 1 end
            ME.worst_on = string.format("%s/%s b%.2f mask %s mode %s f%.0f (fed f%.0f)", tostring(bank), tostring(mid), b, tostring(mask), tostring(mode), fr, fed)
        end
        return
    end
    if t < 2.0 then
        if not ME.off_t and b <= 0.05 then ME.off_t = t - 1.0 end
        return
    end
    -- then this game's own roar on our copy's layer 3, as bot B's game played it with the copy's AI off and the
    -- runner's lycan quiet (1500/50 over and over, 2026-12-01): it isn't the runner's, so it must not show
    if not ME.own_t then
        ME.own_t = now
        local tl = sdk.find_type_definition("via.motion.TreeLayer")
        for _, mm in ipairs(tl:get_methods()) do
            if mm:get_name() == "changeMotion" and #(mm:get_param_types() or {}) == 6 then pcall(mm.call, mm, l3, 1500, 50, 0.0, 0.0, 2, 0) break end
        end
        pcall(l3.call, l3, "set_BlendRate", 1.0)
        return
    end
    if not ME.own_off and b <= 0.05 then ME.own_off = now - ME.own_t end
    if now - ME.own_t > 0.6 then
        local on = ME.on_frames > 0 and ME.on_ok / ME.on_frames or 0
        if (ME.real or 0) > ME.on_frames * 0.2 then
            ME.result = string.format("SKIP the friend's lycan %s roared meanwhile: its own layer 3 came in %d of %d frames (run again)", id, ME.real, ME.on_frames)
            return
        end
        local ok = on >= 0.8 and ME.off_t ~= nil and ME.off_t <= 0.5 and ME.own_off ~= nil and ME.own_off <= 0.3
        ME.result = (ok and "PASS" or "FAIL") .. string.format(" %s: with the runner's layer 3: 1500/50 at blend 0.6 in %.0f%% of frames (last %s, want >= 80%%);"
            .. " without it: blend at most 0.05 %s (want within 0.5 s); this game's own roar on it: at most 0.05 %s (now %.2f, want within 0.3 s)",
            id, on * 100, tostring(ME.worst_on), ME.off_t and string.format("after %.2f s", ME.off_t) or "never",
            ME.own_off and string.format("after %.2f s", ME.own_off) or "never", b)
    end
end)
return "running: layer 3 on " .. id .. " for 1 s, then off"
