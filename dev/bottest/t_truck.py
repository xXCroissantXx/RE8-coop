"""t_truck.py (two bots at c02_1_CultHouse 800: truck.sh brings them there): the truck out of the burning barn, driven out with the real keys by A
first and by B much later. The friend's story mustn't take the truck from under the slower one (2026-12-24: a soft lock)."""
import os, re, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
S, good, n = open("snip/events_now.lua", encoding="utf-8").read(), 0, 0


def check(what, ok, seen=""):
    global good, n
    n += 1; good += bool(ok); print(("PASS " if ok else "FAIL ") + what + (f": {seen}" if seen else ""), flush=True); return ok


def now(c):
    t = lua(c, S, 10)[1]
    g = lambda p: (re.search(p, t) or [None, ""])[1]
    return dict(cut=g(r"cut=(.*?) me "), busy=g(r"running=(\w+)") == "true", step=int(g(r"c02_1_CultHouse=(\d+)") or 0))


def until(c, f, s):
    t0 = time.time()
    while time.time() - t0 < s:
        v = now(c)
        if f(v): return v
        time.sleep(1)
    return None


def drive(c):
    r = subprocess.run([sys.executable, "-I", "botkeys.py", c, "seq", "hold:w:2", "wait:0.5", "f", "wait:0.5", "click:0.5:0.5"], capture_output=True, text=True, timeout=600)
    print("  ", (r.stdout + r.stderr).strip()[-120:])


for c in "AB":
    for f in ("bot_prelude.lua", "story_lib.lua"): lua(c, src(f))
    lua(c, "return B.god_on()")
if not check("both before the truck", all(now(c)["step"] == 800 for c in "AB"), [now(c) for c in "AB"]): sys.exit(1)
lua("A", 'return SR.send_next("c02_1_CultHouse")')
seat = [until(c, lambda v: "c21e400_01" in v["cut"], 60) for c in "AB"]
check("both sit in the truck", all(seat), seat)
time.sleep(2); shown = [lua(c, "return tostring(select(2, coop8_ghost_body()))..' skippable '..tostring(coop8_cutscene_running(os.clock()))", 10)[1].strip() for c in "AB"]
check("no friend's body in the truck, though it can't be skipped", all("false skippable" in x for x in shown), shown)
drive("A")
a = until("A", lambda v: v["step"] >= 1200 and not v["busy"], 100)
check("A drove out", a, a or now("A"))
time.sleep(45); b = now("B")
check("B still sits in it, its story step left alone", "c21e400_01" in b["cut"] and b["step"] == 900 and "c21e420" not in b["cut"], b)
drive("B")
b = until("B", lambda v: "c21e400_01" not in v["cut"], 40)
check("the truck listens to B", b, b or now("B"))
b = until("B", lambda v: v["step"] >= 1200 and not v["busy"], 90)
check("B is out, at the same step, no scene left", b and b["step"] == now("A")["step"], (b or now("B"), now("A")))
print(f"TRUCK {good}/{n}")
