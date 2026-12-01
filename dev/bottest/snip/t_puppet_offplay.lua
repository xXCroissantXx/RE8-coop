-- t_puppet_offplay.lua (dev test, follower side): copies are given back when due even while no player is out - the
-- game parks ours at the origin for scenes and player events, where coop8_in_play() is false (review 2026-12-01: the
-- copies were moved, and given back, only while in play; a scene starting then left them AI-less, without root motion,
-- for the whole scene).
-- Needs an enemy the friend's game runs here. For 1.5 s coop8_in_play answers false and coop8_event_running true (a
-- scene running here, no player out), then both are put back; the friend's next lines make the copies again.
-- PASS: within 0.5 s no copy is left, and each released copy's RootPositionScale is back from 0.
local n0, mcs = 0, {}
for id, pp in pairs(coop8_enemies.puppets) do
    if pp.e == coop8_enemies.tracked[id] then n0 = n0 + 1 mcs[id] = pp.mc end
end
if n0 == 0 then return "SKIP no copy here (the friend's game runs no enemy near)" end
local ME = { t0 = os.clock(), in_play = coop8_in_play, event = coop8_event_running }
TPO = ME
coop8_in_play = function() return false end
coop8_event_running = function() return true end
re.on_frame(function()
    if TPO ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    local n = 0
    for _ in pairs(coop8_enemies.puppets) do n = n + 1 end
    if n == 0 and not ME.gone_t then ME.gone_t = t end
    if t >= 1.5 then
        coop8_in_play, coop8_event_running = ME.in_play, ME.event
        local back, total = 0, 0
        for _, mc in pairs(mcs) do
            total = total + 1
            local ok, v = pcall(mc.get_field, mc, "RootPositionScale")
            if ok and v and v > 0 then back = back + 1 end
        end
        local ok = ME.gone_t ~= nil and ME.gone_t <= 0.5 and back == total
        ME.result = (ok and "PASS" or "FAIL") .. string.format(" %d copies; none left %s (want within 0.5 s); root motion back on %d of %d",
            n0, ME.gone_t and string.format("after %.2f s", ME.gone_t) or "never", back, total)
    end
end)
return "running: no player out, a scene here, for 1.5 s"
