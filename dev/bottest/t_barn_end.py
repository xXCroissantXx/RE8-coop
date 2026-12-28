"""t_barn_end.py <folder> near|far|zero (dev probe; near: both stand in the barn's yard first, far: where the walk left them; barn_end.sh leaves both games at c02_1_BarnMain 500): the end of the lycan siege (c21e160_00/_01: Urias with his
hammer, the arrow in Ethan's leg; the owner, 2026-12-27: neither was to be seen). Pictures and every mesh near the camera every 2 s, in both games."""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
R = sys.argv[1]; P, near = "AB", sys.argv[2] == "near"; os.makedirs(R, exist_ok=True)
MESH = src(os.path.join("snip", "_scene_mesh.lua"))
for c in P:
    for f in ("bot_prelude.lua", "story_lib.lua"): lua(c, src(f))
if near:
    for c, x in zip(P, (-25.4, -26.6)): print(c, lua(c, "return B.warp(%f, -45.9, 147.7)" % x)[1].strip())
    time.sleep(20)
for c in P: print(c, lua(c, "local p=B.player():call('get_Transform'):call('get_Position') return string.format('at %.1f %.1f %.1f',p.x,p.y,p.z)")[1].strip())
print("push", lua("A", 'return SR.send_next("c02_1_BarnMain")')[1].strip(), flush=True)      # (500 -> 600; from there the scene comes by itself)
if sys.argv[2] == "zero":      # (what route_walk.py did till 2026-12-27: a warp to 0 0 0 just before the scene)
    time.sleep(6); print("A to 0 0 0", lua("A", "return B.warp(0.0, 0.0, 0.0)")[1].strip())
t0, seen = time.time(), 0
while time.time() - t0 < 200:
    t = time.time() - t0; run = ""
    for c in P:
        r = lua(c, MESH, 20)[1]; run = run or r.splitlines()[0].split("scenes ")[-1].strip()
        open(f"{R}/t{t:05.1f}_{c}.txt", "w", encoding="utf-8").write(r)
        subprocess.run([sys.executable, "-I", "winshot.py", c, f"{R}/t{t:05.1f}_{c}.png", "0.75"], capture_output=True)
    print("%5.1f" % t, run, lua("A", "return tostring((coop8_story_flows() or {}).c02_1_BarnMain)")[1].strip(), flush=True)
    if "c21e160_01" in run: seen = time.time()
    if seen and time.time() - seen > 10: break
    time.sleep(1)

import re
for c in P:
    hammer, arrow, ur, held = set(), set(), 0, set()
    for f in sorted(os.listdir(R)):
        if not f.endswith(f"_{c}.txt"): continue
        t = open(os.path.join(R, f), encoding="utf-8").read()
        if "c21e160_01" not in t.splitlines()[0]: continue
        for l in t.splitlines():
            if l.startswith("ri3009_WarHammer < em1060"): hammer.add(re.search(r"draw=\w+ on=\w+", l)[0])
            if l.startswith("em1060 <") and "draw=true" in l: ur += 1
            if re.search("arrow", l, re.I) and "draw=true" in l: arrow.add(l.split(" |")[0])
    print(c, "Urias drawn in", ur, "looks; his hammer", hammer, "; arrows drawn", arrow)
