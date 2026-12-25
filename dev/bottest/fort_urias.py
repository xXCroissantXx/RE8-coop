"""fort_urias.py (dev, two linked games at the stronghold's boss, strand at 800): Urias played to the end by both players (t_phases.play_out)"""
import os, sys
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
os.environ["BOSS"] = "em1060"
import t_phases
from t_boss import *  # noqa: F401,F403
U = "c02_6_BranchCastelUnder_Boss/em1060_SpawnInfo"
if __name__ == "__main__":
    for c in "AB":
        lua(c, QUIET)
    t0 = time.time()
    while time.time() - t0 < 40 and not (t_phases.look("A", U) and t_phases.look("B", U)):
        time.sleep(1)
    print("Urias out in both after %.0f s" % (time.time() - t0), flush=True)
    t_phases.play_out("em1060_SpawnInfo", "c02_6_BranchCastelUnder_Boss/em1060_SpawnInfo", "c02_6_SideAdvBranchCastle")
    sys.exit(done("URIAS"))
