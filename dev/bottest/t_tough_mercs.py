"""t_tough_mercs.py (dev test, both games just started in a stage by t_mercs_start.py): t_tough.py's checks where The Mercenaries are fought."""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
for c in "AB": lua(c, snip("keep_unpaused.lua")); lua(c, "return B.god_on()")
print("in an area", fight("tough")); print(lua("A", snip("any_out.lua"))[:160]); time.sleep(7)
sys.exit(subprocess.run([sys.executable, "-I", "-X", "utf8", "-u", "t_tough.py", "any", "same", "mode", "me"]).returncode)
