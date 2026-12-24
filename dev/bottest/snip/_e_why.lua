-- _e_why.lua (dev): each enemy out here: run / copy, held by an event or not, its clip, who is nearer, claims
local me = B.player():call("get_Transform"):call("get_Position")
local fr = coop8_friend_pos and coop8_friend_pos(os.clock())
local o = { "event " .. tostring(coop8_event_running(os.clock())) .. " rank " .. tostring(coop8_enemy_rank) .. " friend's " .. tostring(coop8_enemies.friend_rank) .. " recv " .. tostring(coop8_enemies.move.recv) .. " sent " .. tostring(coop8_enemies.move.sent) .. " cut " .. tostring(coop8_enemies.move.cut) }
for id, e in pairs(coop8_enemies.tracked) do
    local ok, r = pcall(function()
        local p = e.go:call("get_Transform"):call("get_Position")
        local mo = e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l = mo and mo:call("getLayer", 0)
        local d = (p - me):length()
        local df = fr and math.sqrt((fr.px - p.x)^2 + (fr.py - p.y)^2 + (fr.pz - p.z)^2)
        return string.format("%s %s dead=%s jacked=%s clip %s/%s @%.1f,%.1f,%.1f me %.1f friend %.1f aggro %s", id, coop8_enemies.puppets[id] and "copy" or "run", tostring(e.dead),
            tostring(l and l:call("get_Jacked")), tostring(l and l:call("get_MotionBankID")), tostring(l and l:call("get_MotionID")), p.x, p.y, p.z, d, df or -1,
            tostring(coop8_enemies.aggro[id] and coop8_enemies.aggro[id].who or coop8_enemies.aggro[id] ~= nil))
    end)
    o[#o + 1] = ok and r or id .. " " .. tostring(r)
end
return table.concat(o, "\n")
