-- exec_where.lua (dev only): is the Executioner of the real fight out, and where are he and our player
local o, m = {}, B.player():call("get_Transform"):call("get_Position")
for id, e in pairs(coop8_enemies.tracked) do if id:find("em1600_SpawnInfo_Boss", 1, true) and coop8_alive(e.go) then
    local p = e.go:call("get_Transform"):call("get_Position")
    o[#o + 1] = string.format("out=%s copy=%s at %.1f,%.1f,%.1f", tostring(e.go:call("get_DrawSelf")), tostring(coop8_enemies.puppets[id] ~= nil), p.x, p.y, p.z) end end
return table.concat(o, " ") .. string.format(" me %.1f,%.1f,%.1f scene=%s", m.x, m.y, m.z, tostring(coop8_event_running(os.clock())))
