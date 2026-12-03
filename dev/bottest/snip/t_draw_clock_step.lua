-- t_draw_clock_step.lua (dev test, instant): the moment the friend's body, their pose, their arms and the enemy copies
-- are drawn at moves with the game's world after a stall - by the game's own frame time (via.Application
-- ElapsedSecond) through the frames the game makes the lost time up - and jumps only when the game drops the time.
-- RE8 (bot A, 2026-12-02, a spin in re.on_frame): a stall of 0.1-0.78 s is made up exactly - ElapsedSecond at its
-- 33.3 ms cap for the next frames until the game's time has caught up with the wall's; one of 0.82 s and over is
-- dropped (ElapsedSecond ~17 ms, never made up). They were drawn by the frame clock, which is put on the wall at the
-- stall: ahead by the stall in one frame (0.37 m at a jog for 76 ms) while the world moved 33 ms, then at about half
-- the world's speed while the game made the time up.
-- Fed here, frame by frame (the wall's step / ElapsedSecond, ms; "33" is the 33.3 ms cap, "17" 1/60 s): the stalls
-- measured on bot A, 12 steady frames before each, then the measured frames, 13 ms frames at the cap until the time is
-- made up, and 300 steady frames (3.9 s: after a dropped stall the game drops more over the next frames - 17 ms frames
-- while 40-77 ms pass - and the moment, going with the world, catches up at most 4% faster than it).
-- The moment is coop8_draw_clock_step's (without it, the frame clock's, as before).
-- Then long frames for a while (a slow PC, a 30 fps lock with stutters), through RE8's game time as measured (bot A
-- 2026-12-02, slow_obs: ElapsedSecond = min(33.3 ms, the wall's step + the time still owed); once the time owed passes
-- ~0.8 s it is dropped - ElapsedSecond 1/60 for that frame and 9 more - and the world never makes it up). The moment
-- let fall behind with the game jumped ~0.8 s each time the game dropped it (frames of ~49 ms for 6 s: 2 jumps; ~61 ms:
-- 4): where the game can't make the time up, it has to keep up with the wall instead, evenly.
-- PASS: on every frame of a made-up stall, the moment's step over ElapsedSecond within 0.95-1.05; a dropped one: one
-- step onto the wall (the world's own jump) and every other at least 0.95 of ElapsedSecond and at most 10 ms past the
-- wall's own step (the game drops more time over the next frames - 1/60 s while 20-77 ms pass - and the moment keeps up
-- with the wall); never back; never over 30 ms ahead of the wall; at the end within 5 ms of
-- it; 30000 steady frames with ElapsedSecond 0.1% short of the wall's step, then 30000 0.1% over: within 5 ms of the
-- wall throughout. Long frames: no step over 10 ms past both the world's and the wall's own (the jumps were 0.8 s;
-- kept up with the wall by the game's usual loss a frame, a bot's moment then took a step 34 ms past both when the
-- frames got short again), never back, never over 30 ms ahead, at most 0.4 s behind; on the frames the game drops
-- time in (ElapsedSecond under its cap and under the wall's step: 1/60 s while 40-77 ms pass, for ~10 frames after it
-- dropped what it owed), each step at least 0.9 of the wall's (a bot's moment went at ~0.55 of it for the first 3-4).
if not coop8_frame_clock_step then return "FAIL coop8_frame_clock_step missing" end
local MADE_UP = {
    "14.7/15.0 14.1/13.7 107.1/33 21.9/33 17.0/33 11.0/33 14.0/33 11.1/16.1 11.8/11.2 11.2/11.5",
    "10.6/10.3 16.3/16.9 119.9/33 24.0/33 12.1/33 12.9/33 14.8/33 10.4/27.0 13.9/14.0 13.0/12.4",
    "261/33 31/33 10/33 28/33 18/33 16/33 9/33 19/33 13/33 9/33 11/33 14/33",
    "412/33 51/33 16/33 17/33 15/33 9/33 11/33 14/33 13/33 10/33 15/33 10/33",
    "513/33 44/33 31/33 29/33 15/33 21/33 14/33 10/33 9/33 13/33 10/33 17/33",
    "609/33 52/33 37/33 34/33 15/33 26/33 12/33 12/33 21/33 23/33 17/33 18/33",
    "711/33 49/33 21/33 22/33 10/33 19/33 23/33 18/33 23/33 20/33 26/33 17/33",
    "750/33 41/33 16/33 13/33 14/33 28/33 24/33 13/33 16/33 11/33 11/33 13/33",
    "749/33 58/33 17/33 30/33 20/33 16/33 18/33 14/33 13/33 13/33 12/33 13/33",
    "776/33 44/33 17/33 20/33 20/33 30/33 26/33 9/33 13/33 8/33 12/33 15/33",
    "793/33 46/33 31/33 25/33 17/33 13/33 19/33 8/33 9/33 15/33 14/33 14/33",
}
local DROPPED = {
    "815/33 65/17 20/17 13/17 19/17 18/17 13/17 17/17 11/17 19/17 17/17 19/19",
    "920/17 77/17 15/17 14/17 17/17 40/17 24/17 22/17 21/17 13/17 16/16 15/15",
    "1016/17 45/17 10/17 14/17 27/17 17/17 10/17 19/17 8/17 15/17 9/9 8/7",
}
local CAP = 100 / 3
local function frames(s, made_up)
    local f = {}
    for _ = 1, 12 do f[#f + 1] = { 13, 13 } end
    local debt, from = 0, nil
    for w, e in s:gmatch("([%d%.]+)/([%d%.]+)") do
        local dw, el = tonumber(w), tonumber(e)
        if el == 33 then el = CAP elseif el == 17 then el = 50 / 3 end
        f[#f + 1] = { dw, el }
        if dw > 60 then from = true end
        if from then debt = debt + dw - el end
    end
    while made_up and debt > 1e-6 do
        local el = math.min(CAP, 13 + debt)
        f[#f + 1] = { 13, el }
        debt = debt - (el - 13)
    end
    for _ = 1, 300 do f[#f + 1] = { 13, 13 } end
    return f
end
local step = coop8_draw_clock_step
local bad, lo, hi, n_frames, jumps_seen, dlo, dhi, dpast = {}, 9, 0, 0, 0, 9, 0, -1
local function run(name, f, made_up)
    local wall, fc, d, st = 1000.0, 1000.0, 1000.0, {}
    local jumps = 0
    for i, fr in ipairs(f) do
        local dw, el = fr[1] / 1000, fr[2] / 1000
        wall = wall + dw
        local nfc = coop8_frame_clock_step(fc, el, wall)
        local nd = step and step(d, el, wall, dw, st) or nfc
        local r = (nd - d) / el
        n_frames = n_frames + 1
        if nd < d then bad[#bad + 1] = string.format("%s frame %d: back %.1f ms", name, i, (d - nd) * 1000) end
        if nd - wall > 0.03 + 1e-9 then bad[#bad + 1] = string.format("%s frame %d: %.1f ms ahead of the wall", name, i, (nd - wall) * 1000) end
        if not made_up and math.abs(nd - wall) < 1e-9 and jumps == 0 and r > 1.05 then jumps = jumps + 1 jumps_seen = jumps_seen + 1
        elseif made_up then
            lo, hi = math.min(lo, r), math.max(hi, r)
            if (r < 0.95 or r > 1.05) and #bad < 12 then bad[#bad + 1] = string.format("%s frame %d: step %.2f of the frame's time (wall %.1f ms, el %.1f ms)", name, i, r, fr[1], fr[2]) end
        else
            local past = (nd - d) - math.max(el, dw)
            dlo, dhi, dpast = math.min(dlo, r), math.max(dhi, r), math.max(dpast, past)
            if (r < 0.95 or past > 0.01) and #bad < 12 then bad[#bad + 1] = string.format("%s frame %d: step %.2f of the frame's time, %.1f ms past the wall's (wall %.1f ms, el %.1f ms)", name, i, r, past * 1000, fr[1], fr[2]) end
        end
        fc, d = nfc, nd
    end
    if not made_up and jumps == 0 then bad[#bad + 1] = name .. ": no jump onto the wall (the game dropped the time)" end
    if math.abs(d - wall) > 0.005 then bad[#bad + 1] = string.format("%s: %.1f ms off the wall at the end", name, (d - wall) * 1000) end
end
for i, s in ipairs(MADE_UP) do run("made-up stall " .. i, frames(s, true), true) end
for i, s in ipairs(DROPPED) do run("dropped stall " .. i, frames(s, false), false) end
-- steady frames, ElapsedSecond 0.1% short of the wall's step and then 0.1% over
local drift = 0
do
    local wall, d = 1000.0, 1000.0
    local ST = {}
    for i = 1, 60000 do
        local el = (i <= 30000) and 0.013 * 0.999 or 0.013 * 1.001
        wall = wall + 0.013
        local prev = d
        d = step and step(d, el, wall, 0.013, ST) or coop8_frame_clock_step(d, el, wall)
        drift = math.max(drift, math.abs(d - wall))
        if d < prev then bad[#bad + 1] = "drift: back" break end
    end
    if drift > 0.005 then bad[#bad + 1] = string.format("drift: %.1f ms off the wall", drift * 1000) end
end
-- long frames, through RE8's game time (see the top)
local seed = 7
local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648 return seed / 2147483648 end
local function game()
    local g = { D = 0, fixed = 0 }
    return function(ws)
        if g.fixed > 0 then g.fixed = g.fixed - 1 return 1 / 60 end
        local el = math.min(CAP / 1000, ws + g.D)
        local D = g.D + ws - el
        if D > 0.8 then g.D, g.fixed = 0, 9 return 1 / 60 end
        g.D = D
        return el
    end
end
local SLOW = {
    { "25 fps", 750, function() return 0.040 + (rnd() - 0.5) * 0.002 end },
    { "20 fps", 600, function() return 0.050 + (rnd() - 0.5) * 0.002 end },
    { "16 fps, 55-67 ms frames", 300, function() return 0.061 + (rnd() - 0.5) * 0.012 end },
    { "frames of 30-40 ms", 900, function() return 0.030 + rnd() * 0.010 end },
    { "30 fps lock, a 0.15 s stall every second", 620, function(i) return (i % 31 == 0) and 0.15 or (1 / 30 + (rnd() - 0.5) * 0.004) end },
    { "25 fps, a 0.2 s stall every 2 s", 510, function(i) return (i % 51 == 0) and 0.2 or 0.040 end },
    { "20 fps for 6 s, then 75 fps", 570, function(i) return i <= 120 and 0.050 + (rnd() - 0.5) * 0.016 or 1 / 75 end },
    { "16 fps for 6 s, then 60 fps", 216, function(i) return i <= 96 and 0.061 + (rnd() - 0.5) * 0.016 or 1 / 60 end },
}
local slow_jumps, slow_past, slow_behind, slow_frames, drop_n, drop_lo = 0, 0, 0, 0, 0, 9
for _, sc in ipairs(SLOW) do
    local el_of, wall, d, st = game(), 1000.0, 1000.0, {}
    local behind, jumps = 0, 0
    for i = 1, 60 + sc[2] do
        local ws = (i <= 60) and 1 / 75 or sc[3](i - 60)
        local el = el_of(ws)
        wall = wall + ws
        local nd = step and step(d, el, wall, ws, st) or coop8_frame_clock_step(d, el, wall)
        if i > 60 then
            slow_frames = slow_frames + 1
            local past = (nd - d) - math.max(el, ws)
            slow_past = math.max(slow_past, past)
            if past > 0.01 then
                jumps = jumps + 1
                if jumps <= 2 and #bad < 12 then bad[#bad + 1] = string.format("%s frame %d: a step of %.0f ms (the world's %.1f, the wall's %.1f)", sc[1], i - 60, (nd - d) * 1000, el * 1000, ws * 1000) end
            end
            if el < CAP / 1000 - 0.001 and el < ws - 0.001 then
                drop_n, drop_lo = drop_n + 1, math.min(drop_lo, (nd - d) / ws)
                if (nd - d) < 0.9 * ws and #bad < 12 then bad[#bad + 1] = string.format("%s frame %d: the game drops time, a step of %.1f ms (the world's %.1f, the wall's %.1f)", sc[1], i - 60, (nd - d) * 1000, el * 1000, ws * 1000) end
            end
            if nd < d and #bad < 12 then bad[#bad + 1] = string.format("%s frame %d: back %.1f ms", sc[1], i - 60, (d - nd) * 1000) end
            if nd - wall > 0.03 + 1e-9 and #bad < 12 then bad[#bad + 1] = string.format("%s frame %d: %.1f ms ahead of the wall", sc[1], i - 60, (nd - wall) * 1000) end
            behind = math.max(behind, wall - nd)
        end
        d = nd
    end
    slow_jumps, slow_behind = slow_jumps + jumps, math.max(slow_behind, behind)
    if behind > 0.4 and #bad < 12 then bad[#bad + 1] = string.format("%s: %.0f ms behind the wall", sc[1], behind * 1000) end
end
return (#bad == 0 and "PASS" or "FAIL") .. string.format(" %d stalls (%d made up, %d dropped), %d frames%s: the moment's step over the"
    .. " frame's time %.3f-%.3f (want 0.95-1.05), jumps onto the wall %d (want %d, the dropped stalls), the other steps after a"
    .. " dropped one %.3f-%.3f of the frame's time (want >= 0.95), at most %.1f ms past the wall's (want <= 10), steady drift %.1f ms"
    .. " (want <= 5); long frames (%d runs, %d frames): jumps %d"
    .. " (want 0; the largest step %.1f ms past the world's and the wall's, want <= 10), most behind %.0f ms (want <= 400),"
    .. " %d frames the game drops time in: the moment's step at least %.2f of the wall's (want >= 0.9)",
    #MADE_UP + #DROPPED, #MADE_UP, #DROPPED, n_frames, step and "" or " (no coop8_draw_clock_step: the frame clock's moment)",
    lo, hi, jumps_seen, #DROPPED, dlo, dhi, dpast * 1000, drift * 1000, #SLOW, slow_frames, slow_jumps, slow_past * 1000, slow_behind * 1000,
    drop_n, drop_lo)
    .. (#bad > 0 and ("; " .. table.concat(bad, "; ", 1, math.min(#bad, 12))) or "")
