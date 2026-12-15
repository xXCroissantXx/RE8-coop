"""t_goto_fall.py (dev test, two bots, slot 3): A falls from 14 m up in the village square; B's "Go to my friend" is refused
while A falls and takes B there once A has landed.    python -I t_goto_fall.py"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


OFF = "if BOT_WALK then BOT_WALK.follow2 = false end return B.god_on()"
D = "local s = coop8_friend_pos(os.clock()) local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.1f %.1f %.1f', coop8_friend_fall_speed(os.clock()), math.sqrt((s.px-p.x)^2+(s.pz-p.z)^2), s.py)"
GO = "local r = coop8_go_to_friend(os.clock()) return tostring(r)"
lua("A", OFF), lua("B", OFF)
lua("B", "return B.warp(26.0, -34.3, 89.0)")
lua("A", "return B.warp(11.8, -35.0, 86.0)")
time.sleep(1.5)
# B's own frame loop tries as soon as it sees A falling fast: a try over the bridge would come too late
print(lua("B", """_G.GF = { } re.on_frame(function() if not GF or GF.r ~= nil then return end
local v = coop8_friend_fall_speed(os.clock()) if v > 4.5 then GF.v = v local p = B.player():call('get_Transform'):call('get_Position') local r = coop8_go_to_friend(os.clock()) GF.r = r == nil and 'refused' or tostring(r)
local q = B.player():call('get_Transform'):call('get_Position') GF.moved = math.sqrt((q.x-p.x)^2+(q.y-p.y)^2+(q.z-p.z)^2) end end) return 'watching'"""))
lua("A", "return B.warp(11.8, -21.0, 86.0)")
time.sleep(3.5)
fall = lua("B", "return string.format('%s %s %s', tostring(GF.v), tostring(GF.r), tostring(GF.moved))").split()
d0 = lua("B", D).split()
go = lua("B", GO)
time.sleep(1.0)
d1 = lua("B", D).split()
print("while falling (m/s, answer, moved):", fall, "| landed, distance", d0[1], "go:", go, "distance now", d1[1])
ok = fall[0] != "nil" and fall[1] == "refused" and float(fall[2]) < 0.2 and float(d0[1]) > 8 and float(d1[1]) < 4
print("PASS" if ok else "FAIL")
