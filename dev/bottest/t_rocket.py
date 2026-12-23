"""t_rocket.py (dev test, both games in slot 3): the Gyrojet's rocket in the friend's game (coop8_rocket.lua). B gets the pistol in memory,
fires; A must fly one per shot: drawn, on B's line, away again after. Nothing is saved, nothing unlocked."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
bad = 0


def check(n, ok, got=""):
    global bad
    bad += not ok
    print("PASS" if ok else "FAIL", n, "|", str(got)[:300], flush=True)


WATCH = """RK = { frames = {}, seen = {} }
if not RK_H then RK_H = true re.on_pre_application_entry("PrepareRendering", function() pcall(function()
  for i, o in ipairs(coop8_rocket.pool) do if o.go:call("get_DrawSelf") then local p = o.tr:call("get_Position")
    local r for _, x in pairs(coop8_rocket.air) do if x.o == o then r = x end end
    local off = r and ((p.x-r.x)^2+(p.y-r.y)^2+(p.z-r.z)^2) - ((p.x-r.x)*r.dx+(p.y-r.y)*r.dy+(p.z-r.z)*r.dz)^2 or -1
    RK.frames[#RK.frames+1] = off RK.last = string.format("%.2f %.2f %.2f v %s trail %s", p.x, p.y, p.z, r and r.v, tostring(o.trail)) end end end) end) end return 1"""
print("give:", lua("B", snip("_gyro_give.lua")), flush=True)
end = time.time() + 25
while time.time() < end and int(float(lua("A", "return #coop8_rocket.pool") or 0)) < 3:
    time.sleep(0.5)
check("A made its rockets ready when B took the pistol", lua("A", "return #coop8_rocket.pool") in ("3", "3.0"), lua("A", "return #coop8_rocket.pool"))
lua("A", WATCH)
f0 = float(lua("A", "return coop8_rocket.flown"))
s0 = float(lua("B", "return coop8_rocket.sent"))
lua("B", (f"GF_AT = {{ {sys.argv[1]} }} " if len(sys.argv) > 1 else "") + snip("_gyro_fire.lua"))
time.sleep(4)
lua("B", "BOT_FIGHT.test = nil return 1")
time.sleep(1.5)
sent, flown = float(lua("B", "return coop8_rocket.sent")) - s0, float(lua("A", "return coop8_rocket.flown")) - f0
check("B told of its rockets", sent >= 2, sent)
check("A flew one for each", sent == flown and flown > 0, flown)
check("each was drawn", float(lua("A", "return #RK.frames")) >= flown > 0, lua("A", "return #RK.frames .. ' frames, last ' .. tostring(RK.last)"))
check("on B's line", lua("A", "for _, f in ipairs(RK.frames) do if f < -0.5 or f > 0.01 then return 'off ' .. f end end return 'ok'") == "ok")
check("none left in the air", lua("A", "local n = 0 for _, o in ipairs(coop8_rocket.pool) do if o.busy or o.go:call('get_DrawSelf') then n = n + 1 end end for _ in pairs(coop8_rocket.air) do n = n + 1 end return n") in ("0", "0.0"))
print("== PASS" if not bad else f"== {bad} FAIL")
