"""badges_test.py: runs coop8_badges_test.lua without a game (needs lupa).   python -X utf8 dev/badges_test.py [another coop8_badges.lua]"""
import os, sys
from lupa import lua54
here = os.path.dirname(os.path.abspath(__file__)).replace("\\", "/")
L = lua54.LuaRuntime(unpack_returned_tuples=True)
L.globals()["SCRIPT"] = (sys.argv[1] if len(sys.argv) > 1 else here + "/../reframework/autorun/coop8_badges.lua").replace("\\", "/")
sys.exit(1 if L.execute(open(here + "/coop8_badges_test.lua", encoding="utf-8").read()) else 0)
