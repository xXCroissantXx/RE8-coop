"""t_press_off.py (two bots in the village, after t_press.py): where collision must not hold: the handcuffs (a story prop in hand), either crouched,
one down, a scene (and the friend's body isn't drawn then). Each: A walks straight at B and must come through. The states are given to the
mod's own questions (the bots can't play the handcuff chase)."""
import re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done  # noqa: E402
exec(open("t_press.py", encoding="utf-8").read().split("r, at, b = run(7)")[0].split("# noqa: E402\n", 1)[1])
DRAWN = "local b=coop8_ghost_body and coop8_ghost_body() if not b then return -1 end local v=b if type(b)=='table' then v=b[1] or b.go end return v:call('get_DrawSelf') and 1 or 0"
CASES = (("handcuffs in A's hands", "A", "coop8_weapons_holding_prop"), ("A crouched", "A", "coop8_ghost_crouching"), ("B crouched", "B", "coop8_ghost_crouching"))
def scenes():
    """a scene of either player's: no collision (that the bodies are hidden is seen in real scenes: route_walk.py's BODY lines, t_truck.py)"""
    def drawn(c): return int(float(lua(c, DRAWN) or -1))
    for who, other in (("A", "B"), ("B", "A")):
        was = [drawn(c) for c in "AB"]
        lua(who, "PO_KEEP=coop8_event_running coop8_event_running=function() return true end return 1"); time.sleep(1.5)
        try: off, seen = lua(who, "return tostring(coop8_press.off)"), {c: drawn(c) for c in "AB"}
        finally: lua(who, "coop8_event_running=PO_KEEP PO_KEEP=nil return 1")
        time.sleep(1.5); back = [drawn(c) for c in "AB"]
        check(f"{who} in a scene: no collision", off == "event", off)
        check(f"... and both are seen again after", back[0] > 0 and back[1] > 0, back)


if "scenes" in sys.argv: scenes(); sys.exit(done("SCENES"))
for name, who, fn in CASES if len(sys.argv) < 2 else CASES[:1] * 3:
    lua(who, f"PO_KEEP={fn} {fn}=function() return true end return 1"); time.sleep(.6)
    try: r, _, _ = run(3)
    finally: lua(who, f"{fn}=PO_KEEP PO_KEEP=nil return 1")
    m = min((q[1] for q in r), default=9)
    check(f"{name}: straight through", m < 0.5, (m, lua("A", "return tostring(coop8_press.off)..' '..tostring(coop8_press.s.off)")))
    time.sleep(.5)
scenes()
r, _, _ = run(3); m = min(q[1] for q in r); check("and it holds again after", m > 0.5, m)
done("PRESS_OFF")
