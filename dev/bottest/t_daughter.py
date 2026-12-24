"""t_daughter.py (fresh.sh first): the daughter of the castle's armoury (em1261_Spawn_Witch_04) hurt by one player for 14 s, then by the other, again and again: she
changes hands each time (every 10 s at most) and must go on fighting. When she stands still for 8 s, what her head is at is written down."""
import os, sys, time
os.environ.setdefault("ONLY", "c02_2_Sub_ArsenalBattle")
import runpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import t_phases
from t_boss import *  # noqa: F401,F403
I = "c02_2_EnemySet_Witch/em1261_Spawn_Witch_04"
TH = f"TH_ID='{I}' " + open("snip/_think.lua", encoding="utf-8").read()
res = {}


def fight(name, i, flow):
    if i != I: return
    t0, last, still, worst, hands, was, said = time.time(), None, time.time(), 0, 0, None, 0
    while time.time() - t0 < float(os.environ.get("FIGHT_S", "200")) and alive_now():
        a, b = t_phases.look("A", i), t_phases.look("B", i)
        if not a or not b or a["dead"] == b["dead"] == "true": break
        c = "A" if a["copy"] == "false" else "B"; r = a if c == "A" else b
        if c != was: hands += was is not None; print("%5.1f she is run by %s: %s ended=%s clip %s %s/%s hp %s" % (time.time() - t0, c, r["act"], r["ended"], r["clip"], r["frame"], r["last"], r["hp"]), flush=True); was = c
        m = (r["act"], r["clip"], r["frame"])
        if m != last: last, still, said = m, time.time(), 0
        s = time.time() - still; worst = max(worst, s)
        if s > 8 and said < 2:
            said += 1; print("%5.1f STILL in %s: %s" % (time.time() - t0, c, lua(c, TH)[:1500]), flush=True)
            if said == 2: print("     her own restart:", lua(c, f"coop8_enemies.tracked['{i}'].up:call('get_think'):call('restart') return 'called'")[-20:], flush=True); res["restart"] = time.time()
        lua("AB"[int((time.time() - t0) / 14) % 2], f"return B.hurt('{i}', 20)")
        time.sleep(1.0)
    print("  end after %.0f s, A %s\n  B %s" % (time.time() - t0, t_phases.look("A", i), t_phases.look("B", i)))
    check("she changed hands", hands >= 3, hands); check("she never stands still", worst < 8, "%.0f s" % worst); check("both games run", alive_now())
    lua("A", "return SR and 'x'"); sys.exit(done("DAUGHTER"))


t_phases.play_out = fight
sys.argv = ["castle_fights.py", "25"]
runpy.run_path("castle_fights.py", run_name="__main__")
