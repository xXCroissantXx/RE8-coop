"""castle_fights.py (two bots, fresh.sh first): Castle Dimitrescu walked as a player does (route_walk.py: his way loads the rooms the fights are in),
each daughter and Lady Dimitrescu's last form beaten by both players on the way (t_phases.py's play_out).
    python -I -X utf8 -u castle_fights.py [minutes]        RESUME=1: from where both games stand; ONLY=<a fight's line>: only that one started"""
import os, re, subprocess, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
os.environ["BOSS"], os.environ["WALK_BOSS"] = r"em(1230|126\d)", "em126 em1230"
import t_boss_tour as tour
import t_phases
from t_boss import *  # noqa: F401,F403

OUT = "results/bosses/castle_walk.txt"


# the fights' own story lines: from which main step (a guess, from the order of the castle's rooms), and their starting zones
FIGHTS = {"c02_2_Sub_UnderGroundWitchBattle": 500, "c02_2_Sub_HallWitchBattle": 700, "c02_2_Sub_UnderGroundMadamBattle": 1150, "c02_2_Sub_LibraryBattle": 1300,
          "c02_2_Sub_ArsenalBattle": 1400, "c02_2_Sub_ConsertHallBattle": 1500, "c02_2_Sub_RoofTopBattle": 1800, "c02_2_Sub_BossBattle": 2000}
_z = {}
for _l in open("results/soft/Chapter2_2_route.txt", encoding="utf-8"):
    _c = _l.rstrip("\n").split("\t"); _m = re.search(r"(-?\d+\.\d+) (-?\d+\.\d+) (-?\d+\.\d+) obj", _l)
    if _c[0] in FIGHTS and _c[1] == "0" and _m and _m.group(1) != "0.00": _z.setdefault(_c[0], []).append(_m.groups())
FIGHTS = {n: (v, _z.get(n, [])) for n, v in FIGHTS.items() if n in os.environ.get("ONLY", n)}
tried, walked = set(), {}


def flows(c): return dict(x.split("=") for x in lua(c, "local s='' for k,v in pairs(coop8_story_flows() or {}) do s=s..k..'='..tostring(v)..' ' end return s").split() if "=" in x)


if __name__ == "__main__":
    before, end, done_ids, walks = saves(), time.time() + 60 * float(sys.argv[1] if len(sys.argv) > 1 else 40), {}, 0
    if not check("both games in the castle", bool(os.environ.get("RESUME")) or meet("slot4")): raise SystemExit(1)
    for c in "AB": lua(c, open(join(HERE, "story_lib.lua"), encoding="utf-8").read()); lua(c, QUIET)
    open(OUT, "w").close(); last = None
    while time.time() < end and alive_now():
        f = flows("A"); main = int(f.get("c02_2_Main", "0") or 0)
        if main >= 2300: break
        out = [i for i in tour.awake_bosses("A") if i in tour.awake_bosses("B")]
        new = [i for i in out if i not in done_ids]
        if new:
            i = new[0]; done_ids[i] = main
            sub = next((k for k, v in f.items() if k.endswith("Battle") and v not in ("0", "nil") and k.startswith("c02_2_Sub")), "c02_2_Main")
            print(f"== {i} at main {main}, its fight {sub}={f.get(sub)}: " + " ".join(f"{k[6:]}={v}" for k, v in f.items() if "Battle" in k), flush=True)
            b = see("B", i); go((b["x"], b["y"], b["z"])); time.sleep(4)
            for c in "AB": winshot.main(["", c, f"results/castle_{i.split('/')[-1]}_{c}.png", "0.5"])
            t_phases.play_out(i.split("/")[-1], i, sub); continue
        # a fight's own story line: started by its zone, or (a door, a state) once the main line is where the game has it; then walked by itself
        going = next((n for n in FIGHTS if f.get(n, "0") not in ("0", "nil") and n not in tried), None)
        if not going:
            for n, (since, zones) in FIGHTS.items():
                if n in tried or f.get(n) != "0" or main < since: continue
                for z in zones[:2]:
                    for c in "AB": lua(c, "return B.warp(%s, %s, %s)" % z)
                    time.sleep(3)
                    if flows("A").get(n) != "0": break
                if flows("A").get(n) == "0": print(n, "started by hand:", lua("A", f'return SR.send_next("{n}")')[-40:]); time.sleep(3)
                going = n; break
        if going and walked.get(going, 0) >= 4: tried.add(going); continue
        if going: walked[going] = walked.get(going, 0) + 1
        r = subprocess.run([sys.executable, "-I", "-X", "utf8", "-u", "route_walk.py", "2" if going else "1", "--stop-boss", "--only", going or "c02_2_Main"], capture_output=True, text=True,
                           encoding="utf-8", env=dict(os.environ, QUICK="1", SKIP="1", WALK_DONE=" ".join(done_ids)), timeout=700)
        walks += 1; open(OUT, "a", encoding="utf-8").write(r.stdout + r.stderr[-800:])
        for x in re.findall(r"^== .*", r.stdout, re.M): print("  ", x[:150], flush=True)
        now = flows("A")
        if going and "no flow can advance" in r.stdout: tried.add(going); continue
        if now == last and not going: print("the walk doesn't go on from here"); break
        last = now
    f = flows("A"); print("beaten:", done_ids, "now", {k: v for k, v in f.items() if "Battle" in k or "Main" in k})
    check("the daughters and the last form were fought", sum("em126" in i for i in done_ids) >= 3 and any("em1230" in i for i in done_ids), list(done_ids))
    check("the story stands at the same step in both", flows("A").get("c02_2_Main") == flows("B").get("c02_2_Main"), (flows("A").get("c02_2_Main"), flows("B").get("c02_2_Main")))
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("CASTLE"))
