-- _press_log.lua (dev only): where our player is against PRESS_AT = {x, z}, every frame, into PRESS_LOG (time, distance, along the way east, height)
PRESS_LOG, PRESS_GEN = {}, (PRESS_GEN or 0) + 1
local g, t0 = PRESS_GEN, os.clock()
re.on_frame(function()
    if g ~= PRESS_GEN or #PRESS_LOG > 1500 or not PRESS_AT then return end
    local ok, p = pcall(function() return B.player():call("get_Transform"):call("get_Position") end)
    if ok and p then PRESS_LOG[#PRESS_LOG + 1] = string.format("%.2f,%.3f,%.2f,%.2f,%s", os.clock() - t0, math.sqrt((p.x - PRESS_AT[1]) ^ 2 + (p.z - PRESS_AT[2]) ^ 2), p.x - PRESS_AT[1], p.y, coop8_press.s.through == true and "1" or "0") end
end)
return "on"
