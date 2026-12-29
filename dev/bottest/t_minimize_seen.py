"""t_minimize_seen.py [A|B] (dev; both games in play and linked): while one player's window is minimised, does their body still move in the friend's game?
The minimised player walks on the slot-3 lane (no keys, no focus)."""
import ctypes, sys, threading, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import start_pair as sp, stop_probe
from hwlib import lua, check, done
c = "B" if "B" in sys.argv[1:] else "A"; o = "A" if c == "B" else "B"
SEEN = "local f = coop8_ghost_where and coop8_ghost_where() return f and string.format('%.2f %.2f %.2f', f.x, f.y, f.z) or 'nil'"
ME = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)"
lua(o, stop_probe.read("bot_prelude.lua"), 30)
h = sp.window_of(sp.copy_pids()[c]); show = ctypes.windll.user32.ShowWindow
try:
    show(h, 7); time.sleep(2)
    r = stop_probe.run(c, "sprint", 13.64, -35.25, 90.53, 132.5, hold=2.0)
    a, b = lua(c, ME).split(), None
    for _ in range(10):
        time.sleep(.4); b = lua(o, SEEN).split(); a = lua(c, ME).split()
    print("own", a, "seen", b)
    lua(c, "return B.warp(16.0, -35.25, 88.0)"); time.sleep(2.5); a2, b2 = lua(c, ME).split(), lua(o, SEEN).split(); print("own", a2, "seen", b2)
finally: show(h, 4)
near = lambda p, q: len(q) == 3 and sum((float(p[i]) - float(q[i])) ** 2 for i in (0, 2)) < .15
check("minimised, the player still runs", bool(r) and r["top"] > 3.5, r and r["top"])
check("the friend sees them where they are", near(a, b), (a, b)); check("and again after a move", near(a2, b2) and not near(a, b2), (a2, b2))
sys.exit(done("MINIMIZE_SEEN"))
