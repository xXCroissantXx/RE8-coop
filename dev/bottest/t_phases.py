"""t_phases.py (dev test, two bots, linked): a boss beaten by two players in normal hits, start to end: python -I t_phases.py miranda|armour|... (t_boss.py's
BOSSES). Hits come from A, from B and from both at the same moment. All the way: the health and the phase agree in both games, one game runs it, and it never
stands still for more than 12 s; at the end it is beaten in both, or the story goes on in both."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from hwlib import snip
LOOK = snip("_boss_look.lua")
HIT = float(os.environ.get("HIT", "0.04"))
K = ("hp", "max", "dead", "copy", "phase", "form", "act", "ended", "clip", "frame", "last", "jacked")


def look(c, i):
    v = lua(c, f"BOSS_ID='{i}' " + LOOK).split()
    return dict(zip(K, v)) if len(v) == len(K) else None


def strike(cs, i, n):
    for c in cs:
        lua(c, f"return B.hurt('{i}', {n:.1f})")


def play(name):
    flow = stage(name)
    if flow:
        play_out(name, BOSSES[name][1], flow)


def play_out(name, i, flow):
    node = lambda: [lua(c, f"return tostring(coop8_story_flows()['{flow}'])") for c in "AB"]
    n0, t0, k, worst, apart, two, still, moved, scene_two = node(), time.time(), 0, 0, 0, 0, 0, {}, 0
    last, over, off_t = None, False, None
    while time.time() - t0 < float(os.environ.get("FIGHT_S", "420")):
        if not alive_now():
            break
        a, b = look("A", i), look("B", i)
        n = node()
        if n[0] == n[1] != n0[0] or not a and not b or a and b and a["dead"] == b["dead"] == "true":
            over = True; break
        if a and b:
            key = (a["phase"], b["phase"], a["form"], b["form"], a["copy"], b["copy"])
            if key != last or k % 6 == 0:
                print("  %5.1f A %s\n        B %s  story %s" % (time.time() - t0, " ".join(a.values()), " ".join(b.values()), n), flush=True); last = key
            differs = abs(float(a["hp"]) - float(b["hp"])) > 2 or a["phase"] != b["phase"] or a["form"] != b["form"]
            off_t = (off_t or time.time()) if differs else None
            if off_t: worst = max(worst, time.time() - off_t)
            ev = [lua(c, "return tostring(coop8_event_running(os.clock()) == true) .. ' ' .. tostring(coop8_running_scenes and coop8_running_scenes() or '')") for c in "AB"]
            if a["copy"] == b["copy"]:        # (while a scene runs in a game, each game plays its own on purpose: counted apart)
                in_scene = any(e.startswith("true") for e in ev)
                scene_two += in_scene; two += not in_scene
                print("  %5.1f both run it, scene in A: %s, in B: %s" % (time.time() - t0, *ev), flush=True)
            r = a if a["copy"] == "false" else b
            m = (r["act"], r["clip"], r["frame"])
            if m != moved.get("m"): moved = {"m": m, "t": time.time()}
            still = max(still, time.time() - moved["t"])
        busy = any(lua(c, "return tostring(coop8_event_running(os.clock()) == true)") == "true" for c in "AB")
        if a and b and not busy and float(a["hp"]) > 0:
            strike(("A", "B", "AB")[k % 3], i, float(a["max"]) * HIT); k += 1
        time.sleep(1.2)
    print("  end: %.0f s, %d rounds, story %s -> %s\n  A %s\n  B %s" % (time.time() - t0, k, n0, node(), look("A", i), look("B", i)))
    check(name + ": it was there and was fought", k > 0, "%d rounds" % k)
    check(name + ": health and phase agree (apart at most 5 s)", worst < 5, "%.1f s" % worst)
    check(name + ": run by one game", two <= 3, "%d looks (and %d while a scene ran)" % (two, scene_two))
    check(name + ": never stands still", still < 12, "%.1f s" % still)
    check(name + ": beaten, or the story goes on, in both", over)
    alive(name)


if __name__ == "__main__":
    before, at = saves(), None
    for name in sys.argv[1:]:
        print("==", name, flush=True)
        if BOSSES[name][0] != at:
            at = BOSSES[name][0]
            if not check(name + ": both games in " + at, meet(at), ""):
                at = None; continue
        play(name)
    check("saves unchanged", saves() == before)
    sys.exit(done("PHASES"))
