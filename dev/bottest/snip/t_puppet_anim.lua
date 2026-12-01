-- t_puppet_anim.lua (dev test, the follower side): over PA_SECS s, how often the followed enemy's layer 0 plays the
-- clip the runner's lines say (bank and clip). The playtest: combat animations weren't seen on the other player.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local id = PA_ID
if not id then return "SKIP PA_ID not set (an enemy the friend runs, in a fight here)" end
local ME = { t0 = os.clock(), frames = 0, match = 0, clips = {}, mism = {} }
TPA = ME
re.on_frame(function()
    if TPA ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    local pp = coop8_enemies.puppets[id]
    -- (not while it is held - a lycan grabbing: its pose comes in "ep" lines, its own clips are left alone)
    if pp and pp.s and not pp.ep_buf then
        local mo = pp.e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l0 = mo and mo:call("getLayer", 0)
        local bk, mid = l0 and safe(l0.call, l0, "get_MotionBankID"), l0 and safe(l0.call, l0, "get_MotionID")
        ME.frames = ME.frames + 1
        -- (the runner's clip at the moment our copy plays: its lines are played back 0.15 s behind, 2026-12-01)
        local s = pp.s
        local rt = coop8_ghost_render_time and coop8_ghost_render_time(os.clock())
        if rt and pp.lines and #pp.lines > 0 then local _, cur = coop8_enemies_line_at(pp.lines, rt) s = cur and cur.f or s end
        local want = math.floor(s[8]) .. "/" .. math.floor(s[9])
        ME.clips[want] = true
        if bk == s[8] and mid == s[9] then ME.match = ME.match + 1
        else local k = tostring(bk) .. "/" .. tostring(mid) .. " vs " .. want ME.mism[k] = (ME.mism[k] or 0) + 1 end
    end
    if t > (PA_SECS or 20) then
        local n = 0 for _ in pairs(ME.clips) do n = n + 1 end
        local worst = {}
        for k, v in pairs(ME.mism) do worst[#worst + 1] = { k = k, v = v } end
        table.sort(worst, function(a, b) return a.v > b.v end)
        local ws = {} for i = 1, math.min(5, #worst) do ws[#ws + 1] = worst[i].k .. " x" .. worst[i].v end
        local ratio = ME.frames > 0 and ME.match / ME.frames or 0
        -- (an id that isn't a copy here at all - a leftover PA_ID from another place - says so)
        if ME.frames == 0 then ME.result = "SKIP " .. id .. " wasn't followed here (no copy of it): set PA_ID to an enemy the friend runs" return end
        ME.result = ((ME.frames > 100 and ratio >= 0.85 and n >= 3) and "PASS" or "FAIL") ..
            string.format(" followed %d frames, same clip as the runner %.0f%%, %d different runner clips (want >= 85%%, 3+); off: %s",
                ME.frames, ratio * 100, n, table.concat(ws, "; "))
    end
end)
return "measuring " .. id
