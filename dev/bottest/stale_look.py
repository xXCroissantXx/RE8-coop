"""stale_look.py <A|B> [n] (dev): the player's place as the frame computes it and as it is read while drawing, and where the friend sees them"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip
SEEN = "local f = coop8_ghost_where and coop8_ghost_where() return f and string.format('%.2f %.2f %.2f', f.x, f.y, f.z) or 'nil'"
def look(c):
    r = dict(l.split(": ", 1) for l in lua(c, "WW_READ = true " + snip("_where_when.lua")).splitlines() if ": " in l)
    g = lambda k: " ".join(r.get(k, "?").split()[:3]); return f"{c} computed {g('LateUpdateBehavior')} | drawing {g('on_frame')} | friend sees {lua('AB'.replace(c, ''), SEEN)}"
if __name__ == "__main__":
    for c in "AB": lua(c, snip("_where_when.lua"))
    for _ in range(int(sys.argv[2]) if len(sys.argv) > 2 else 1): time.sleep(.5); print(look(sys.argv[1]), flush=True)
