"""t_exec_boss.py (two bots, fresh.sh first): the Executioner's real fight (Rose, Chapter10_1 main 2100, c10_1_Boss 100..500). His weak spots are broken
phase by phase by both players' shots; the game itself moves the story on at each phase, in each game: no step may be left out in either.
    python -I -X utf8 -u t_exec_boss.py          RESUME=1: from where both games stand"""
import os, re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from hwlib import snip
BOSS = "em1600_SpawnInfo_Boss"
def step(c, f): return int(re.sub(r"\D", "", lua(c, f"return tostring(coop8_story_flows()['{f}'])")) or 0)
def look(c, do="nil"):
    t = lua(c, f"EX_HIT={do} " + snip("_exec.lua"))
    return next((b for b in re.split(r"\n(?=\S)", t) if BOSS in b.split("\n")[0]), "")
def cores(t): return [(float(m[1]), m[2] == "true", m[3] == "true") for m in re.finditer(r"health=([\d.]+)/\d+ .*?<isOpen>=(\w+) <isDead>=(\w+)", t)]
def steps(c, f): return [int(x) for x in re.findall(f + r"=(\d+)", lua(c, snip("exec_steps.lua")))]
if __name__ == "__main__":
    before = saves()
    import ch10_pair
    if not check("both games in Chapter10_1", bool(os.environ.get("RESUME")) or ch10_pair.pair("Chapter10_1")): raise SystemExit(1)
    for c in "AB": lua(c, open("story_lib.lua", encoding="utf-8").read()); lua(c, "return B.god_on()"); lua(c, snip("exec_steps.lua"))
    busy = lambda: any(lua(c, "return tostring(coop8_event_running(os.clock()) == true or coop8_in_play() ~= true)") == "true" for c in "AB")
    t, hold, last = time.time(), 0, None
    while time.time() - t < 600 and not (step("B", "c10_1_Main") >= 1900 and look("A") and look("B") and not busy()):
        n = step("B", "c10_1_Main")
        if n != last: print(f"{time.time() - t:4.0f} s main {n}, A {step('A', 'c10_1_Main')}", flush=True); last, hold = n, time.time()
        if busy(): lua("B", "return tostring(coop8_skip_scene('bot'))")
        elif time.time() - hold > 4 and n < 1900: lua("B", 'return SR.send_next("c10_1_Main")'); hold = time.time()
        time.sleep(1.5)
    if not check("he is out in both games", bool(look("A")) and bool(look("B")), (look("A")[:60], look("B")[:60])): raise SystemExit(done("EXECBOSS"))
    where = lambda c: lua(c, snip("exec_where.lua"))
    t = time.time(); was = None
    while time.time() - t < (90 if "look" not in sys.argv else 150):       # (his entrance; then both stand in his arena with him)
        w = [where(c) for c in "AB"]
        if w != was: print(f"{time.time() - t:4.0f} s A {w[0]}\n       B {w[1]}", flush=True); was = w
        if busy() and "watch" not in sys.argv: lua("B", "return tostring(coop8_skip_scene('bot'))")
        if all("out=true" in x and "scene=false" in x for x in w) and "look" not in sys.argv: break
        time.sleep(2)
    for c in "AB": winshot.main(["", c, f"results/exec_boss_{c}.png", "0.5"])
    if "look" in sys.argv: raise SystemExit(0)
    t = time.time()
    one = lambda: sum("copy=true" in where(c) for c in "AB") == 1
    while time.time() - t < 15 and not one(): time.sleep(0.5)
    check("one game runs him, the other follows", one(), [where(c) for c in "AB"])
    check("he stands in his arena in both", all("out=true" in where(c) for c in "AB"), [where(c) for c in "AB"])
    t, last, k, moved, pushed = time.time(), None, 0, time.time(), []
    walked = 0.0
    while time.time() - t < 480 and step("B", "c10_1_Main") < 2200:
        st = {c: look(c) for c in "AB"}; q = {c: cores(st[c]) for c in "AB"}
        now = (step("A", "c10_1_Boss"), step("B", "c10_1_Boss"), step("A", "c10_1_Main"), step("B", "c10_1_Main"), [[d for _, _, d in q[c]] for c in "AB"])
        if now != last: print(f"{time.time() - t:4.0f} s boss A {now[0]} B {now[1]} main A {now[2]} B {now[3]} broken A {now[4][0]} B {now[4][1]} | {st['B'].splitlines()[:1]}", flush=True); last, moved = now, time.time()
        if busy(): lua("B", "return tostring(coop8_skip_scene('bot'))"); time.sleep(1.5); continue
        # (only a weak spot that is open can be hit, in turn by A, by B and by both at once)
        open_ = [i for i in range(3) if any(len(q[c]) > i and q[c][i][1] and not q[c][i][2] for c in "AB")]
        if open_:
            for c in ("A", "B", "AB")[k % 3]: look(c, "{%d,400}" % open_[0])
            k += 1
        elif time.time() - moved > 40 and time.time() - walked > 15:   # (players who never move: hidden for his warp, he may find no free spot by them, and waits: bots 2026-12-30)
            walked = time.time(); i = int(walked / 15) % 3
            for c, p in zip("AB", ((-69.0, -430.0), (-66.6, -426.3), (-68.0, -428.0))[i:] + ((-69.0, -430.0), (-66.6, -426.3), (-68.0, -428.0))[:i]): lua(c, f"return B.warp({p[0]}, -178.9, {p[1]})")
            print(f"{time.time() - t:4.0f} s the players walk on: {i}", flush=True)
        elif time.time() - moved > 150:            # (a step that waits for something used, or for him to open one up: written down as pushed)
            f = "c10_1_Boss"; pushed.append(step("B", f)); print("   pushed on from", pushed[-1], st["A"], "\n", st["B"], flush=True)
            lua("B", f'return SR.send_next("{f}")'); moved = time.time()
        time.sleep(0.7)
    for c in "AB": print(c, re.sub(r"^.*?(?=[\d.]+ c10_1_Main=1900)", "", lua(c, snip("exec_steps.lua"))))
    a, b = ([s for s in steps(c, "c10_1_Boss") if s] for c in "AB");       # (0: before he is out)
    print("pushed", pushed)
    check("the fight went through the same steps in both, none left out", a == b and a == sorted(a) and len(a) >= 4 and all(y - x == 100 for x, y in zip(a, a[1:])), (a, b))
    check("he is beaten, the story goes on in both", step("A", "c10_1_Main") == step("B", "c10_1_Main") >= 2200, (step("A", "c10_1_Main"), step("B", "c10_1_Main")))
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("EXECBOSS"))
