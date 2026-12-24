"""t_house_look.py <folder> <wait s> [far] (dev probe; far: only A waits in the house, B stays where the walk left it): both games at c02_1_BarnMain 110: the first house's scene (c21e120_00: the old man, the lycan
through the ceiling, the bitten hand), pictures and the objects near the camera every few seconds, both games."""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
R, wait = sys.argv[1], float(sys.argv[2]); os.makedirs(R, exist_ok=True)
for c in "AB":
    for f in ("bot_prelude.lua", "story_lib.lua"): lua(c, src(f))
if wait:
    for c in ("A" if "far" in sys.argv else "AB"): print(c, lua(c, "return B.warp(-6.5, -44.6, 157.5)")[1].strip())
    time.sleep(wait)
LOOK = src(os.path.join("snip", "_house_mesh.lua"))
def look(tag):
    for c in "AB":
        open(f"{R}/{tag}_{c}.txt", "w", encoding="utf-8").write(lua(c, LOOK, 20)[1])
        subprocess.run([sys.executable, "-I", "winshot.py", c, f"{R}/{tag}_{c}.png", "0.75"], capture_output=True)
look("before")
print(lua("A", 'return SR.send_next("c02_1_BarnMain")')[1].strip()); t0 = time.time()
while time.time() - t0 < 100:
    look("t%03d" % (time.time() - t0)); time.sleep(1.5)

# the props the scene moves: did each play a clip, and was the lycan seen inside (below the ceiling)?
import re
for c in "AB":
    props, axe = {}, False
    for f in sorted(os.listdir(R)):
        if f.startswith("t") and f.endswith(f"_{c}.txt"):
            for l in open(os.path.join(R, f), encoding="utf-8"):
                m = re.match(r"(sm8\S+_(?:Event\S*)) .* clip (\S+)/", l)
                if m: props[m[1]] = props.get(m[1], False) or m[2] not in ("4294967295", "-")
                m = re.match(r"em1240 .* draw=true .* y=(-[\d.]+)", l)
                if m and float(m[1]) < -43.5: axe = True
    print(c, "moved:", [k for k, v in props.items() if v], "STILL:", [k for k, v in props.items() if not v], "| lycan came down:", axe)
    need = ("sm84_150_Curtain_00_Event", "sm83_082_Roof_01_EventBreak", "sm84_014_HutTable_00_EventBreak")
    print("PASS" if all(props.get(k) for k in need) else "FAIL", c, "the scene moves the house's curtain, roof and table")
