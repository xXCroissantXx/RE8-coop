-- _confirm_vs_scan.lua (dev probe): every frame, does the cheap look (confirm) keep an enemy the scan then says is gone?
local E = coop8_enemies
CVS = { frames = 0, missed = 0, most = 0, ids = {} }
local ME = CVS
re.on_pre_application_entry("PrepareRendering", function()
    if CVS ~= ME or ME.stop then return end
    if not E.confirm(os.clock(), true) then return end
    local had, n = {}, 0
    for id, e in pairs(E.tracked) do had[id] = e.addr n = n + 1 end
    local t = os.clock() while os.clock() - t < 0.0021 do end      -- (past validate's 2 ms window)
    if not E.validate(os.clock()) then return end
    ME.frames, ME.most = ME.frames + 1, math.max(ME.most, n)
    for id, a in pairs(had) do
        local e = E.tracked[id]
        if not e or e.addr ~= a then ME.missed = ME.missed + 1 ME.ids[#ME.ids + 1] = id end
    end
end)
return "watching"
