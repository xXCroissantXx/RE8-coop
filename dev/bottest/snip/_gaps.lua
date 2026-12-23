-- _gaps.lua (dev only): GP: this game's frame times and the longest silence of enemy lines since the last read.  GP_READ() -> text, and starts anew
GP = { t = os.clock(), last = os.clock(), n = 0, worst = 0, line = nil, silent = 0, lines = 0 }
if not GP_H then GP_H = true re.on_frame(function()
    local now = os.clock()
    GP.worst = math.max(GP.worst, now - GP.last) GP.n = GP.n + 1 GP.last = now
    local newest = nil
    for _, pp in pairs(coop8_enemies.puppets or {}) do local a = pp.recv if type(a) == "number" and (not newest or a > newest) then newest = a end end
    if newest then GP.silent = math.max(GP.silent, now - newest) end
end) end
function GP_READ()
    local s = os.clock() - GP.t
    local r = string.format("%.0f fps, longest frame %.2f s, longest silence %.2f s, over %.0f s", GP.n / s, GP.worst, GP.silent, s)
    GP.t, GP.n, GP.worst, GP.silent = os.clock(), 0, 0, 0
    return r
end
return "on"
