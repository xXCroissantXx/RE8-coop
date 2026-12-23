"""t_marks_slots.py (dev, a game in play at slot 3): a friend's used key slots and key doors are in our save record too: python -I t_marks_slots.py [B]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, ROWS  # noqa: E402
C = sys.argv[1] if len(sys.argv) > 1 else "B"
REC = snip("_slotrec.lua")
WHAT = {"useslot sm80_390_Well_00_ItemGetLock@28.1,-35.1,81.2/Fsm_ItemUse": "Fsm_ItemUse<sm80_390_Well_00_ItemGetLock@28.1",
        "useslot sm80_075_TempleGate_00_3KeyLock@2.2,-34.6,82.2/CheckTemplateGate_ItemPosB": "ItemUseCheck<CheckTemplateGate_ItemPosB",
        "keydoor sm81_051_WoodDoor_01_Door_KeyOpen2@14.6,-40.6,130.5": "sm81_051_WoodDoor_01_Door_KeyOpen2<"}
rec = lambda k: next((l.split()[2:] for l in lua(C, REC).splitlines() if k in l), ["gone"])
was = {k: rec(k) for k in WHAT.values()}
check("untouched, and saved as untouched", all(w[-1] == "0" for w in was.values()), was)
for ev in WHAT:
    lua(C, f'for _, h in ipairs(coop8_event_handlers) do pcall(h, "{ev}") end return 1'); time.sleep(.5)
time.sleep(2)
# (the key door's part of the world is off at this point of the story: the word waits till the story puts it there)
door = [k for k in WHAT.values() if "WoodDoor" in k][0]
check("a door our story hasn't put there yet: the word waits", lua(C, "return tostring(next(coop8_gimmicks.kd_pending) ~= nil)") == "true" and rec(door)[-1] == "0", rec(door))
lua(C, """local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local g = sc:call("findGameObject(System.String)", "sm81_051_WoodDoor_01_Door_KeyOpen2"):call("get_Transform"):call("get_Parent"):call("get_GameObject") g:call("set_UpdateSelf", true) g:call("set_DrawSelf", true) return 1""")
time.sleep(6)
for ev, k in WHAT.items():
    r = rec(k)
    check(f"{ev.split('@')[0]}: used here too, and saved so", r[0] != was[k][0] and r[-1] != "0", (was[k], r))
print("PASS" if all(ROWS) else "FAIL", f"{sum(ROWS)}/{len(ROWS)}")
