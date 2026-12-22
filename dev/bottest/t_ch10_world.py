"""t_ch10_world.py (dev only, 2026-12-22): Shadows of Rose, a guest at the expansion's menu with no save of theirs loads the host's
world: game A plays CHAPTER (changed on the way: an item more, a door open, moved on), B gets A's world and stands in it.
    python -I t_ch10_world.py [Chapter10_3]      (starts both games itself; nothing is saved: the bots' save guard)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch10_start as C, start_pair as sp, title_only
ch = sys.argv[1] if len(sys.argv) > 1 else "Chapter10_3"
bad = []


def check(name, ok, got=""):
    print("PASS" if ok else "FAIL", name, "|", got, flush=True)
    if not ok:
        bad.append(name)


def wait_for(c, code, want, secs):
    end = time.time() + secs
    while time.time() < end:
        r = lua(c, code)
        if want(r):
            return r
        time.sleep(1)
    return lua(c, code)


CENSUS = """local n, d, s = 0, 0, {} for f, v in pairs(coop8_check_story() or {}) do s[#s+1] = f .. '=' .. tostring(v) end table.sort(s)
return table.concat(s, ' ')"""
BAG = """local im = sdk.get_managed_singleton('app.InventoryManager') local inv = im:call('get_activeInventory') local o = {}
local td = inv:get_type_definition() for _, f in ipairs(td:get_fields()) do if f:get_name():find('^<hold') or f:get_name():find('tems') then
 local l = inv:get_field(f:get_name()) o[#o+1] = f:get_name() .. ':' .. tostring(l and (pcall(l.call, l, 'get_Count') and l:call('get_Count'))) end end return table.concat(o, ' ')"""
if "stay" not in sys.argv:
    w = C.start("A", ch)
    if "DLC05_2" not in lua("B", C.WHERE):
        lua("B", "local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestBonusContentJump', 'DLCRoot_GE/DLC05/DLC05_2/Chapter10Boot'))")
        C.wait("B", "Chapter10MainMenu", 60)
        time.sleep(3)
print("A", lua("A", C.WHERE)); print("B", lua("B", C.WHERE))
print("A bag", lua("A", BAG)); print("A story", lua("A", CENSUS)[:300])
check("A plays", "play=true" in lua("A", C.WHERE))
print("ask:", lua("B", "HWT = nil return tostring(coop8_hostworld_ask('a bot test', 'A', function(ok, why) HWT = tostring(ok) .. ' ' .. tostring(why) end))"))
r = wait_for("B", "return tostring(HWT) .. ' ' .. tostring(coop8_hostworld_progress())", lambda r: not r.startswith("nil"), 60)
check("A's world came", r.startswith("true"), r + " | " + lua("B", "return tostring(coop8_hostworld.text and #coop8_hostworld.text) .. ' rose ' .. tostring(coop8_hostworld_text_rose(coop8_hostworld.text))"))
if r.startswith("true"):
    print("load:", lua("B", "HWL = nil return tostring(coop8_hostworld_load_bare(true, false, function(ok, why) HWL = tostring(ok) .. ' ' .. tostring(why) end))"))
    r = wait_for("B", "return tostring(HWL)", lambda r: r != "nil", 20)
    print("jump:", r)
    end, w = time.time() + 120, None                 # (the game's own "Continue" prompt after a load: answered as a player does)
    while time.time() < end and not w:
        lua("B", snip("nk_confirm.lua"))
        w = C.wait("B", "play=true pl", 2)
    check("B plays", w is not None, w or lua("B", C.WHERE))
    time.sleep(6)
    print("A", lua("A", C.WHERE)); print("B", lua("B", C.WHERE))
    sa, sb = lua("A", CENSUS), lua("B", CENSUS)
    check("the same story", sa == sb, sb[:200])
    check("the same bag", lua("A", BAG) == lua("B", BAG), lua("B", BAG))
    print("B state", lua("B", "return 'borrowed ' .. tostring(coop8_hostworld.borrowed) .. ' coop ' .. tostring(coop8_coopsave.coop) .. ' check ' .. tostring(coop8_check_state and coop8_check_state())"))
print("== " + ("PASS" if not bad else "FAIL: " + "; ".join(bad)))
