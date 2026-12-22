"""dev stress: python -I release_storm.py <seconds> B:release:100 [A:control:100] (a fourth part names an application entry instead of on_frame)
Runs snip/release_storm.lua in each named copy at the same time; says which are still drawing frames at the end."""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
sys.stdout.reconfigure(encoding="utf-8")
import v8bots
secs = float(sys.argv[1]); jobs = {}
for a in sys.argv[2:]:
    b, mode, n, at = (a.split(":") + ["on_frame"])[:4]; jobs[b] = (mode, int(n), at)
src = open(os.path.join(HERE, "snip", "release_storm.lua"), encoding="utf-8").read()
log = {b: v8bots.COPIES[b] + "/re2_framework_log.txt" for b in jobs}
size = {b: os.path.getsize(log[b]) for b in jobs}
def tail(b):
    with open(log[b], encoding="utf-8", errors="replace") as f:
        f.seek(size[b]); return f.read()
for b, (mode, n, at) in jobs.items():
    print(b, v8bots.lua(b, "STORM_N = %d STORM_MODE = '%s' STORM_AT = '%s' return 1" % (n, mode, at), 10)[0], v8bots.lua(b, src, 20))
t0, state, seen = time.time(), {b: "alive" for b in jobs}, {b: (0, time.time()) for b in jobs}
while time.time() - t0 < secs and "alive" in state.values():
    time.sleep(1)
    for b in jobs:
        if state[b] != "alive": continue
        t = tail(b); k = t.count("[storm]"); el = time.time() - t0
        if k != seen[b][0]: seen[b] = (k, time.time())
        if "Exception occurred" in t:
            head = open(log[b], encoding="utf-8", errors="replace").read(200000)
            base = int(re.search(r"Game Module Addr: ([0-9a-f]+)", head).group(1), 16)
            rip = re.search(r"RIP: ([0-9a-f]+)", t[t.index("Exception occurred"):])
            state[b] = "CRASHED after %.0f s at %s" % (el, "re8+0x%x" % (int(rip.group(1), 16) - base) if rip else "?")
        elif time.time() - seen[b][1] > 12:
            state[b] = "FROZEN after %.0f s" % (seen[b][1] - t0)
for b in jobs:
    lines = re.findall(r"\[storm\] [^\n]+", tail(b))
    print(b, jobs[b], state[b] if state[b] != "alive" else "SURVIVED %.0f s" % (time.time() - t0), "| last:", lines[-1] if lines else None)
    if state[b] == "alive": v8bots.lua(b, "STORM.gen = STORM.gen + 1 return 1", 5)
