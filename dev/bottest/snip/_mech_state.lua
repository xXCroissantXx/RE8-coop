-- _mech_state.lua (dev only): "step riding held friend's-mech-drawn friend's-body-shown hp player-xyz dist-to-friend's-mech guide"
local m, F = coop8_mech, coop8_mech.F
local p = B.player():call("get_Transform"):call("get_Position")
local d = -1
if F.go and coop8_alive(F.go) then local q = F.go:call("get_Transform"):call("get_Position") d = math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2) end
local core = coop8_player_core()
local e = coop8_enemies.tracked["c02_7_EnemySet_boss/em1310_SpawnInfo"]
local mo = B.player():call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local _, sh = coop8_ghost_body()
return table.concat({ tostring((coop8_story_flows() or {}).c02_7_Main), tostring(core and core:call("get_isRideCannonRoader")), tostring(mo:call("getLayer", 0):call("get_Jacked")),
    tostring(F.go ~= nil and F.go:call("get_DrawSelf")), tostring(sh), e and string.format("%.0f", e.dc:call("get_health")) or "nil", string.format("%.1f,%.1f,%.1f", p.x, p.y, p.z), string.format("%.1f", d) }, " ")
