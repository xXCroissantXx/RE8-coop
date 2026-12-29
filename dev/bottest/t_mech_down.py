"""t_mech_down.py (dev test; right after `mech_run.py out`): going down in a mech. A's mech is beaten: it is down, not destroyed; B drives up and gets
it running again; then both are beaten: the game is over for both, and after Restart both are back in the fight."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done, saves, into_play  # noqa: E402
DC, S, FIRE = snip("_mech_dc.lua"), snip("_mech_state.lua"), snip("_mech_fire.lua")
MOVE = """local m = coop8_mech_own() local p = m.go:call("get_Transform"):call("get_Position") p.x, p.z = %s, %s
m.go:call("getComponent(System.Type)", sdk.typeof("app.MoveController")):call("warp(via.vec3, via.Quaternion)", p, m.go:call("get_Transform"):call("get_Rotation")) return "moved" """
AT = 'local p = coop8_mech_own().go:call("get_Transform"):call("get_Position") return p.x .. " " .. p.z'
DOWN = "return tostring(coop8_revive.downed)"
def hp(c):
    r = lua(c, "local m = coop8_mech_own() return m and tostring(m.dc:call('get_health')) .. ' ' .. tostring(m.dc:call('get_isDead')) or 'none'"); print("  ", c, r); return r
def beat(c):
    for _ in range(3):
        lua(c, 'DO="kill" ' + DC); time.sleep(.5)
        if lua(c, DOWN) == "true": break
def wait(c, q, want, s):
    t = time.time()
    while time.time() - t < s:
        if lua(c, q) == want: return True
        time.sleep(.4)
    return False
before = saves()
for c in "AB": lua(c, "B.god_off() coop8_revive_off = nil return 1")
lua("B", "PUT={-240.0,-31.0,215.0} " + snip("_mech_put.lua")); time.sleep(2)
beat("A"); time.sleep(1.5)
def why():                                                  # (2026-12-27, once: A's whole game stood still, its Lua went on. What it was doing, for the next time)
    import subprocess
    R = open("t_focus_pause.py", encoding="utf-8").read().split('READ = """', 1)[1].split('"""', 1)[0]
    for c in "AB": print("  WHY", c, lua(c, R), "|", lua(c, 'local ok, r = pcall(function() local t = sdk.find_type_definition("app.PauseProxy") return string.format("status %x request %x", t:get_field("PauseStatusBits"):get_data(nil) or -1, t:get_field("PauseRequestBits"):get_data(nil) or -1) end) return tostring(r)'))
    time.sleep(1)
    for c in "AB": print("  WHY 1 s later", c, lua(c, R), "|", lua(c, S)); subprocess.run([sys.executable, "-I", "winshot.py", c, f"results/soft/mech_down_still_{c}.png", "0.5"])
if lua("A", DOWN) != "true": why()
check("A is down", lua("A", DOWN) == "true"); check("A's mech isn't destroyed", hp("A").endswith("false")); check("B knows", lua("B", "return tostring(coop8_revive.friend_down)") == "true")
p = lua("A", AT).split(); lua("A", MOVE % (float(p[0]) + 3, p[1])); time.sleep(1); q = lua("A", AT).split()
check("it is held in place", abs(float(q[0]) - float(p[0])) < 1.2, (p, q))
up = False
for k in range(14):                                        # (he may knock B away: they drive back, as anybody would)
    b = lua("B", AT).split(); d = ((float(b[0]) - float(p[0])) ** 2 + (float(b[1]) - float(p[1])) ** 2) ** .5
    if k == 0 or d > 8.5: print("   B %.1f m off: drives up" % d, lua("B", MOVE % (float(p[0]) + 6.5, p[1])))
    if wait("A", DOWN, "false", 1): up = True; break
print("   B's body as A sees it:", lua("A", "local f=coop8_ghost_where and coop8_ghost_where() return f and f.x..' '..f.z or 'nil'"), "B is at", lua("B", AT))
check("B drives up: A is up again", up); h = hp("A")
check("the mech runs again, with some health", h.endswith("false") and float(h.split()[0]) > 200, h)
GUNS = "local u = coop8_mech_own().go:call('getComponent(System.Type)', sdk.typeof('app.CharacterUpdater')) return tostring(u:call('get_characterCore'):call('get_disableShoot'))"
check("its guns are on again", lua("A", GUNS) == "false")
b0 = b1 = lua("A", S).split()[5]
for k in range(5):                                         # (he walks about: a shot may miss)
    lua("A", 'FIRE="place" ' + FIRE); time.sleep(.7); lua("A", 'FIRE="cannon" ' + FIRE); time.sleep(1.8); b1 = lua("A", S).split()[5]
    if float(b1) < float(b0): print("   shot", k + 1); break
check("and its cannon hits", float(b1) < float(b0), (b0, b1))
beat("A"); check("A is down again", lua("A", DOWN) == "true"); beat("B")
over = {c: wait(c, "return tostring(B.game_over())", "true", 25) for c in "AB"}
check("both down: game over in both", all(over.values()), over)
if all(over.values()):
    for c in "AB": print("  ", c, lua(c, "return B.retry()"))
    time.sleep(8)
    r = {c: into_play(c, 70) for c in 'AB'}                 # (it waits at the game's own "Continue")
    print({c: lua(c, DC) for c in "AB"})
    check("after Restart both play on (a bot can't save: its Restart loads an older save, not the fight)", all(r.values()), r)
    check("nobody is still down", all(lua(c, DOWN) == "false" for c in "AB"))
check("saves unchanged", saves() == before)
done("MECH_DOWN")
