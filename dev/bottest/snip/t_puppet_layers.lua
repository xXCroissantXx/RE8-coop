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
    -- (the runner's layers at the moment our copy plays: its lines are played back 0.15 s behind, 2026-12-01)
    local xl = pp and pp.xl
    local rt = coop8_ghost_render_time and coop8_ghost_render_time(os.clock())
    if pp and rt and pp.lines and #pp.lines > 0 then local _, cur = coop8_enemies_line_at(pp.lines, rt) if cur then xl = cur.xl end end
    if pp then ME.followed = true end
    if pp and xl then
        local mo = pp.e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        for li, x in pairs(xl) do
            local l = mo:call("getLayer", li)
            ME.frames = ME.frames + 1
            if safe(l.call, l, "get_MotionBankID") == x[1] and safe(l.call, l, "get_MotionID") == x[2] then ME.match = ME.match + 1 end
            ME.seen = ME.seen + 1
        end
    end
    if os.clock() - ME.t0 > (PL_SECS or 20) then
        local r = ME.frames > 0 and ME.match / ME.frames or 0
        -- (an id that isn't a copy here at all - a leftover PL_ID from another place - says so)
        if not ME.followed then ME.result = "SKIP " .. id .. " wasn't followed here (no copy of it): set PL_ID to an enemy the friend runs" return end
        ME.result = ((ME.frames >= 60 and r >= 0.85) and "PASS" or "FAIL") ..
            string.format(" extra-layer frames %d, same as the runner %.0f%% (want 60+ frames, >= 85%%)", ME.frames, r * 100)
    end
end)
return "measuring extra layers of " .. id
