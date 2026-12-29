"""t_minimize.py (dev; both games in play and linked): does a co-op game stand still when its window is minimised, or when the game believes it was tabbed out of?
Only A's window, shown and hidden without giving it the focus. `flags`: each of UserServiceManager's background flags set by hand instead."""
import ctypes, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import start_pair as sp
from hwlib import lua, check, done
READ = open("t_focus_pause.py", encoding="utf-8").read().split('READ = """', 1)[1].split('"""', 1)[0]
USM = "local u = sdk.get_managed_singleton('app.UserServiceManager') "
FL = USM + "local o = {} for _, n in ipairs({'isApplicationDeactivated','isApplicationSuspended','isBackgroundExecution','isNeedPause','isNeedPauseRequest','isWaitConnectDevice'}) do o[#o+1] = n .. '=' .. tostring(u:get_field('<' .. n .. '>k__BackingField')) end return table.concat(o, ' ') .. ' necessary=' .. tostring(u:call('get_isNecessaryPauseOnBackground'))"
def frame(c): r = lua(c, READ); return float(r.split("motion ")[1].split()[0]) + float(r.split(" own ")[1].split()[0])      # (enemies near, if any, and the player's own body)
def moves(c):
    f = [frame(c)]
    for _ in range(3): time.sleep(.4); f.append(frame(c))
    return len(set(f)) > 1
def look(tag, want=True):
    r = lua("A", READ); m = moves("A"); print("  ", tag, "|", r, "|", lua("A", FL), flush=True); return check(f"{tag}: A's world goes on", m == want)
look("as it is")
if "flags" in sys.argv:
    for n in ("isApplicationDeactivated", "isApplicationSuspended", "isBackgroundExecution", "isNeedPause", "isNeedPauseRequest"):
        lua("A", USM + f"u:set_field('<{n}>k__BackingField', true) return 1"); time.sleep(1.2); look(n)
        lua("A", USM + f"u:set_field('<{n}>k__BackingField', false) return 1"); time.sleep(1.2); look("after " + n)
else:
    h = sp.window_of(sp.copy_pids()["A"]); show = ctypes.windll.user32.ShowWindow
    try: show(h, 7); time.sleep(3); look("minimised"); time.sleep(4); look("minimised, 7 s")
    finally: show(h, 4)
    time.sleep(3); look("back")
    # alone, the game's own pause stays
    lua("A", "coop8_nopause_on_real = coop8_nopause_on_real or coop8_nopause_on coop8_nopause_on = function() return false end return 1")
    try: show(h, 7); time.sleep(3); look("minimised, playing alone", False)
    finally:
        show(h, 4); lua("A", "if coop8_nopause_on_real then coop8_nopause_on = coop8_nopause_on_real coop8_nopause_on_real = nil end return 1")
    time.sleep(2); look("back again")
sys.exit(done("MINIMIZE"))
