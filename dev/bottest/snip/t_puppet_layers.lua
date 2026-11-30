-- t_puppet_layers.lua (dev test, follower side): the followed enemy's extra layers (1-7: roars, head, face; a lycan
-- used L3 bank 1500 and L5 bank 1300, bot B 2026-11-29) play what the runner's do. Compares with the runner's
-- extra-layer clips carried in its lines (pp.xl); FAIL when the lines carry none (old runner) or they don't play.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local id = PL_ID
if not id then return "SKIP PL_ID not set (an enemy the friend runs, in a fight here)" end
local ME = { t0 = os.clock(), frames = 0, match = 0, seen = 0 }
TPL = ME
re.on_frame(function()
    if TPL ~= ME or ME.result then return end
    local pp = coop8_enemies.puppets[id]
    if pp and pp.xl then
        local mo = pp.e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        for li, x in pairs(pp.xl) do
            local l = mo:call("getLayer", li)
            ME.frames = ME.frames + 1
            if safe(l.call, l, "get_MotionBankID") == x[1] and safe(l.call, l, "get_MotionID") == x[2] then ME.match = ME.match + 1 end
            ME.seen = ME.seen + 1
        end
    end
    if os.clock() - ME.t0 > (PL_SECS or 20) then
        local r = ME.frames > 0 and ME.match / ME.frames or 0
        ME.result = ((ME.frames >= 60 and r >= 0.85) and "PASS" or "FAIL") ..
            string.format(" extra-layer frames %d, same as the runner %.0f%% (want 60+ frames, >= 85%%)", ME.frames, r * 100)
    end
end)
return "measuring extra layers of " .. id
