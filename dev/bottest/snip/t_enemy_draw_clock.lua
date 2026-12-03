-- t_enemy_draw_clock.lua (dev test): the enemy copies (enemies the friend's game runs) are drawn at the friend's body's
-- moment - coop8_draw_clock: the game's own time, behind the wall after a stall while the game makes the time up - the
-- same wherever in the frame it is asked for, stepping by the game's frame time, through stalls too. They were moved by
-- os.clock() read just before the drawing, a moment of the frame that wanders, in 1 ms steps: unevenly, and a few ms
-- apart from the friend's body (v0.5.8); then by the frame clock, which a stall put ahead by the stall in one frame,
-- then held to the wall while the game made the time up: half the world's speed (v0.5.8, t_draw_clock_step).
-- (No fight on the bots: this reads the moment the copies' callback takes, coop8_enemies_draw_now, just before the
-- drawing and after it, for 3 s, the game stalled here every 0.4 s - a spin in re.on_frame, 70 ms and 0.25 s in turn.)
-- PASS: >= 90 frames; in each, both readings the friend's body's moment (coop8_draw_clock; before it, the frame clock);
-- the steps over the frame's time (via.Application ElapsedSecond): 10th and 90th percentiles within 0.95-1.05, at most
-- 2% outside 0.9-1.1.
if not coop8_enemies_draw_now then return "FAIL coop8_enemies_draw_now missing" end
if not coop8_frame_clock then return "FAIL coop8_frame_clock missing (coop8_ghost not loaded)" end
local body_clock = coop8_draw_clock or coop8_frame_clock
local APP_TD, APP = sdk.find_type_definition("via.Application"), sdk.get_native_singleton("via.Application")
local function app(m) local ok, v = pcall(sdk.call_native_func, APP, APP_TD, m) if ok then return tonumber(v) end return nil end
local ME = { t0 = os.clock(), r = {}, frames = 0, same = 0, maxd = 0, next_stall = os.clock() + 0.4, stalls = 0 }
TEDC = ME
re.on_pre_application_entry("PrepareRendering", function()
    if TEDC ~= ME or ME.result then return end
    ME.pr_n, ME.pr_d = app("get_FrameCount()"), coop8_enemies_draw_now()
end)
re.on_frame(function()
    if TEDC ~= ME or ME.result then return end
    local now = os.clock()
    if now - ME.t0 < 3.0 then
        local n, el = app("get_FrameCount()"), app("get_ElapsedSecond()")
        if n and ME.pr_n == n then
            local d, bc = coop8_enemies_draw_now(), body_clock()
            local diff = math.max(math.abs(ME.pr_d - d), math.abs(ME.pr_d - bc), math.abs(d - bc))
            ME.frames, ME.maxd = ME.frames + 1, math.max(ME.maxd, diff)
            if diff < 1e-6 then ME.same = ME.same + 1 end
            local p = ME.prev
            if p and n == p.n + 1 and el and el > 0 then ME.r[#ME.r + 1] = (ME.pr_d - p.d) / el end
            ME.prev = { n = n, d = ME.pr_d }
        end
        if now >= ME.next_stall then
            ME.stalls = ME.stalls + 1
            local s = (ME.stalls % 2 == 1) and 0.07 or 0.25
            while os.clock() - now < s do end
            ME.next_stall = os.clock() + 0.4
        end
        return
    end
    local r = ME.r
    table.sort(r)
    local function pct(p) return #r > 0 and r[math.max(1, math.floor(#r * p + 0.5))] or 0 end
    local p10, p90 = pct(0.1), pct(0.9)
    local out = 0
    for _, x in ipairs(r) do if x < 0.9 or x > 1.1 then out = out + 1 end end
    local ok = ME.frames >= 90 and ME.same == ME.frames and p10 >= 0.95 and p90 <= 1.05 and out <= 0.02 * #r
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" the copies' moment, %d frames, %d stalls: the body's moment in %d (want all;"
        .. " furthest %.1f ms off%s); its step over the frame's time p10 %.3f p90 %.3f (want 0.95-1.05), %d of %d outside 0.9-1.1"
        .. " (want <= 2%%), min %.2f max %.2f", ME.frames, ME.stalls, ME.same, ME.maxd * 1000,
        coop8_draw_clock and "" or ", no coop8_draw_clock: the frame clock", p10, p90, out, #r, r[1] or 0, r[#r] or 0)
end)
return "running: the copies' moment for 3 s with stalls (read TEDC.result)"
