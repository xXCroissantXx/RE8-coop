"""mech_start.py (dev only): both games at Heisenberg's mech fight: Chapter2_7 with the mech's folder loaded as the factory's end loads it, then the story's own
ride step (c02_7_Main 100): python -I mech_start.py [nostart]"""
import subprocess, sys, time
from os.path import abspath, dirname
HERE = dirname(abspath(__file__)); sys.path.insert(0, HERE)
from hwlib import lua, snip  # noqa: E402
LOAD = """local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local hit local function walk(f) while f and not hit do if tostring(f:call("get_Path")):find("Chapter2/c02_AsyncFolder/st06_Tank$") and (tostring(f:call("get_Path")):find("TPS") ~= nil) == (B.player():call("get_Folder"):call("get_Path"):find("TPS") ~= nil) then hit = f end walk(f:call("get_Child")) f = f:call("get_Next") end end
walk(sc:call("get_FirstFolder")) if hit and not hit:call("get_Active") then hit:call("activate") end return tostring(hit and hit:call("get_Active"))"""
if "nostart" not in sys.argv:
    print(subprocess.run([sys.executable, "-I", HERE + "/main_pair.py", "Chapter2_7"], capture_output=True, text=True).stdout[-160:])
for c in "AB":
    print(c, "mech folder", lua(c, LOAD))
time.sleep(4)
for c in "AB":
    print(c, lua(c, snip("_ride.lua")))
lua("A", "return B.warp(-260.0, -31.0, 240.3)"); lua("B", "return B.warp(-257.0, -31.0, 238.0)"); time.sleep(8)
print(subprocess.run([sys.executable, "-I", HERE + "/ff.py", "c02_7_Main", "100"], capture_output=True, text=True).stdout[-160:])
for _ in range(6):
    time.sleep(3)
    r = [lua(c, snip("_ride.lua")) for c in "AB"]
    print(r[0], "\n   B:", r[1])
    if all("mech" in x and "draw=true" in x.split("mech")[1] for x in r):
        break
