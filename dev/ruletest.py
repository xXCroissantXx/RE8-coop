"""Run pure rule tests (dev/bottest/snip/t_*_rules.lua and the like) without a game: the scripts are loaded against a stand-in for REFramework.
   python dev/ruletest.py enemies,story t_hurt_rules t_scene_rule        (needs lupa; only for tests that touch no game object)"""
import os, sys
from lupa import LuaRuntime
here = os.path.dirname(os.path.abspath(__file__))
L = LuaRuntime(unpack_returned_tuples=True)
L.execute('''
local mt = {}
function stub() return setmetatable({}, mt) end
mt.__index = function(t, k) if type(k) == "number" then return nil end return stub() end      -- (no list of it has anything in it)
local n = 0
mt.__call = function() n = n + 1 if n > 3000 then return nil end return stub() end      -- (a script walking a list to its end finds one)
debug.sethook(function() error("too long " .. debug.traceback()) end, "", 200000000)
sdk, re, log, imgui, json, fs, draw, Vector3f, Quaternion = stub(), stub(), stub(), stub(), stub(), stub(), stub(), stub(), stub()
sdk.get_managed_singleton = function(n) return n == "app.EventSystemApp" and stub() or nil end
sdk.get_native_singleton = function() return nil end
json.load_file = function() return nil end
RT_FRAMES = {} re.on_frame = function(f) RT_FRAMES[#RT_FRAMES + 1] = f end      -- (a test can run the scripts' frames)
''')
def run(path):
    L.globals()["SRC"] = open(path, encoding="utf-8-sig", newline="").read()
    return L.execute('local f, e = load(SRC, "=' + os.path.basename(path) + '") if not f then return "FAIL " .. e end '
                     'local ok, r = pcall(f) debug.sethook() return ok and tostring(r) or "FAIL error " .. tostring(r)')
for s in sys.argv[1].split(","):
    r = run(f"{here}/../reframework/autorun/coop8_{s}.lua")
    if "FAIL" in r: print("load", s, r)
bad = 0
for t in sys.argv[2:]:
    r = run(f"{here}/bottest/snip/{t}.lua"); b = "FAIL" in r; bad += b
    print(t, "\n".join(x for x in r.split("\n") if "FAIL" in x or "BAD" in x) if b else r.split("\n")[0])
sys.exit(1 if bad else 0)
