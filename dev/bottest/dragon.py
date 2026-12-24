"""dragon.py (fresh.sh first): Lady Dimitrescu's last form, the players left where the game puts them (t_phases.py's way moved them to her, out over
the tower's edge).   dragon.py watch [solo]   a minute without a shot, what she does; solo: the sharing of enemies off      dragon.py fight"""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["BOSS"], os.environ["WALK_BOSS"] = "em1230", "em1230"
import t_boss_tour as tour
import t_phases
from t_boss import *  # noqa: F401,F403
ID = "c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo"
before = saves()
if not os.environ.get("HERE_NOW"):
    if not check("both games in the castle", meet("slot4")): sys.exit(1)
    for c in "AB": lua(c, open("story_lib.lua", encoding="utf-8").read()); lua(c, QUIET); lua(c, "return B.god_on()")
    r = subprocess.run([sys.executable, "-I", "-X", "utf8", "-u", "route_walk.py", "30", "--stop-boss", "--only", "c02_2_Main"], capture_output=True, text=True,
                       encoding="utf-8", env=dict(os.environ, QUICK="1", SKIP="1"), timeout=1500)
    print("\n".join(l[:130] for l in r.stdout.splitlines() if l.startswith("== ")))
at = lambda c: lua(c, "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.1f %.1f %.1f',p.x,p.y,p.z)")
print("players", at("A"), "|", at("B"), "she", [short(see(c, ID)) for c in "AB"], flush=True)
if "solo" in sys.argv:
    for c in "AB": print(c, lua(c, "coop8_enemies.solo_test=true for id in pairs(coop8_enemies.puppets) do end return tostring(coop8_enemies.sharing)"))
for c in "AB": winshot.main(["", c, f"results/dragon_{c}.png", "0.5"])
if "watch" in sys.argv:
    t0, last = time.time(), None
    while time.time() - t0 < 70:
        v = [t_phases.look(c, ID) for c in "AB"]
        k = [x and (x["act"], x["ended"], x["copy"]) for x in v]
        if k != last: print("%5.1f" % (time.time() - t0), *["%s: %s ended=%s copy=%s clip %s %s/%s   " % (c, x["act"], x["ended"], x["copy"], x["clip"], x["frame"], x["last"]) if x else "-" for c, x in zip("AB", v)], at("A"), "|", at("B"), flush=True); last = k
        time.sleep(1)
else:
    t_phases.play_out("dragon", ID, "c02_2_Main")
check("saves unchanged", saves() == before)
