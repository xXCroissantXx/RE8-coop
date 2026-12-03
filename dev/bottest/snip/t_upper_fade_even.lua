-- t_upper_fade_even.lua (dev test, the friend's body shown here): the friend's arms (layer 1: a gun held or aimed, the
-- knife) fade in and out by the game's frame time, as the body moves (v0.5.7). By os.clock() in re.on_frame - read at
-- a moment of the frame that wanders 5-22 ms, in 1 ms steps - the weight stepped unevenly (v0.5.8).
-- UF_CYCLES (12) times: the arms on (coop8_ghost_upper: in over 0.15 s), then off (out over 0.3 s), with the clip on the
-- layer now (else 2001) under the body's bank type. Each frame after the fade: layer 1's weight; its step over the
-- frame's time / the fade's length. The arms are left as they were. Partway through each fade (past 0.25 in, below 0.75
-- out) the game stalls here (a spin in re.on_frame, 70 ms and 0.25 s in turn): the fade goes on with the world while the
-- game makes the time up (v0.5.8: by the frame clock, put on the wall at a stall, it went on by the stall in one frame,
-- then at half the world's speed; t_draw_clock_step).
-- PASS: >= 120 steps measured (weights strictly between 0.02 and 0.98), their 10th and 90th percentiles in 0.95-1.05, at
-- most 2% outside 0.9-1.1.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local root, shown = coop8_ghost_body()
if not (root and shown) then return "SKIP the friend's body isn't shown here" end
if not coop8_ghost_upper then return "FAIL coop8_ghost_upper missing" end
local m = safe(root.call, root, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local layer = m and safe(m.call, m, "getLayer", 1)
if not layer then return "SKIP the friend's body has no layer 1" end
local tbt = safe(m.call, m, "get_TargetBankType")
local mid0, br0 = safe(layer.call, layer, "get_MotionID"), safe(layer.call, layer, "get_BlendRate") or 0
local clip = (mid0 and mid0 < 4294967295) and mid0 or 2001
local APP_TD, APP = sdk.find_type_definition("via.Application"), sdk.get_native_singleton("via.Application")
local function app(m2) local ok, v = pcall(sdk.call_native_func, APP, APP_TD, m2) if ok then return tonumber(v) end return nil end
local N = UF_CYCLES or 12
local ME = { t0 = os.clock(), phase = "on", tp = os.clock(), cycles = 0, r = {}, prev = nil, took = false, stalls = 0, stalled = false }
TUF = ME
coop8_ghost_upper(clip, tbt)
re.on_frame(function()
    if TUF ~= ME or ME.result then return end
    local now = os.clock()
    local w = safe(layer.call, layer, "get_BlendRate")
    local n, el = app("get_FrameCount()"), app("get_ElapsedSecond()")
    if w and n and el then
        local p = ME.prev
        if p and n == p.n + 1 and el > 0 and p.w > 0.02 and p.w < 0.98 and w > 0.02 and w < 0.98 then
            local dw = w - p.w
            ME.r[#ME.r + 1] = math.abs(dw) / (el / (dw > 0 and 0.15 or 0.3))
        end
        ME.prev = { n = n, w = w }
    end
    w = w or 0
    if not ME.stalled and ((ME.phase == "on" and w > 0.25 and w < 0.9) or (ME.phase == "off" and w < 0.75 and w > 0.1)) then
        ME.stalled, ME.stalls = true, ME.stalls + 1
        local s = (ME.stalls % 2 == 1) and 0.07 or 0.25
        while os.clock() - now < s do end
    end
    if ME.phase == "on" then
        if w >= 0.98 then ME.took = true end
        if now - ME.tp > 0.6 and not ME.took then
            coop8_ghost_upper(nil)
            ME.result = string.format("SKIP clip %d doesn't take on the friend's arms here (bank type %s): no fade to measure", clip, tostring(tbt))
        elseif now - ME.tp > 0.35 and w >= 0.98 then
            coop8_ghost_upper(nil)
            ME.phase, ME.tp, ME.stalled = "off", now, false
        end
    elseif now - ME.tp > 0.45 and w <= 0.02 then
        ME.cycles = ME.cycles + 1
        if ME.cycles < N then
            coop8_ghost_upper(clip, tbt)
            ME.phase, ME.tp, ME.stalled = "on", now, false
        else
            if mid0 and mid0 < 4294967295 and br0 > 0.5 then coop8_ghost_upper(mid0, tbt) end
            local r = ME.r
            table.sort(r)
            local function pct(q) return #r > 0 and r[math.max(1, math.floor(#r * q + 0.5))] or 0 end
            local p10, p50, p90 = pct(0.1), pct(0.5), pct(0.9)
            local out = 0
            for _, x in ipairs(r) do if x < 0.9 or x > 1.1 then out = out + 1 end end
            local ok = #r >= 120 and p10 >= 0.95 and p90 <= 1.05 and out <= 0.02 * #r
            ME.result = (ok and "PASS" or "FAIL") .. string.format(" the arms' fade over the frame's time, %d steps in %d fades, %d stalls:"
                .. " p10 %.3f p50 %.3f p90 %.3f (want >= 120, 0.95-1.05), %d outside 0.9-1.1 (want <= 2%%), min %.3f max %.3f (clip %d)",
                #r, 2 * N, ME.stalls, p10, p50, p90, out, r[1] or 0, r[#r] or 0, clip)
        end
    end
    if now - ME.t0 > 20 and not ME.result then
        coop8_ghost_upper(nil)
        ME.result = string.format("FAIL stuck in phase %s at weight %.2f after %d cycles", ME.phase, w, ME.cycles)
    end
end)
return string.format("running: the friend's arms in and out %d times (read TUF.result)", N)
