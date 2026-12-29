"""t_overlay.py (dev; both games in play and linked): the Steam overlay in co-op. A's game is told its overlay is up (the answer of via.Steam's own question, no real
overlay): does its world go on? Then again as the game's own System pause (PauseProxy.requestPause)."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, check, done
READ = open("t_focus_pause.py", encoding="utf-8").read().split('READ = """', 1)[1].split('"""', 1)[0]
HOOK = """if not OV then OV = { on = false, asked = 0 }
 local m = sdk.find_type_definition('via.Steam'):get_method('get_GameOverlayActivated')
 sdk.hook(m, function(a) OV.asked = OV.asked + 1 end, function(r) if OV.on then return sdk.to_ptr(1) end return r end) end return 'asked ' .. OV.asked"""
SYS = "local t = sdk.find_type_definition('app.PauseType') local v = t:get_field('System'):get_data(nil) return tostring(pcall(function() sdk.find_type_definition('app.PauseProxy'):get_method('%s'):call(nil, v) end))"
def frame(c): return float(lua(c, READ).split("motion ")[1].split()[0])
def moves(c):
    a = frame(c); time.sleep(.7); b = frame(c); time.sleep(.7); return a != b or b != frame(c)
print(lua("A", HOOK)); time.sleep(2); print(lua("A", HOOK), "|", lua("A", READ))
for tag, on, off in (("overlay", "OV.on = true return 1", "OV.on = false return 1"), ("system pause", SYS % "requestPause", SYS % "releasePause")):
    print(tag, "on:", lua("A", on)); time.sleep(2); r = lua("A", READ); m = moves("A"); mb = moves("B")
    print("  A", r, "\n  A moves", m, "| B moves", mb, "| B", lua("B", READ), flush=True)
    check(f"{tag}: the world goes on in co-op", m)
    print("  off:", lua("A", off)); time.sleep(1.5); check(f"{tag}: and after it", moves("A"))
sys.exit(done("OVERLAY"))
