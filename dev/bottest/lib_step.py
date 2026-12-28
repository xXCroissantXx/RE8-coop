"""lib_step.py (dev only; after t_library.py left both games in the library): moves the library fight's story line on step by step and says who is out where."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import t_boss_tour as tour, winshot
from t_boss import lua
F = "c02_2_Sub_LibraryBattle"
POS = 'local p=B.player():call("get_Transform"):call("get_Position") return string.format("%.1f,%.1f,%.1f",p.x,p.y,p.z)'
st = lambda c: lua(c, f"return tostring(coop8_story_flows()['{F}'])")
for k in range(int(sys.argv[1])):
    print("next:", lua("A", f'return SR.send_next("{F}")')[-60:])
    for i in range(3):
        time.sleep(2.5); r = {c: (st(c), lua(c, POS), [x.split("/")[-1] for x in tour.awake_bosses(c)]) for c in "AB"}
        if i == 2: print("  ", r, flush=True)
winshot.main(["", "A", "results/pre/libs_A.png", "0.5"]); winshot.main(["", "B", "results/pre/libs_B.png", "0.5"])
