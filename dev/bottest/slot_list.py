"""slot_list.py (dev only): every place that takes an item in a chapter of the main story, its rooms loaded by folder a few at a time:
    python -I slot_list.py B Chapter2_4 "^st12_" ["^st10_" ...]      -> results/soft/kinds_<chapter>.txt; prints them short
Also lists every tree that uses items up another way (RemoveItemInventory, CheckHasItem...)."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if 'Chapter10' in sys.argv[2]:
    import ch10_start as cs          # (Shadows of Rose)
    cs.state = lambda g: {'chapter': (lua(g, 'return tostring(coop8_current_chapter())') or '').strip()}
else:
    import ch_start as cs
from hwlib import lua, snip
c, ch, pats = sys.argv[1], sys.argv[2], sys.argv[3:]
if cs.state(c).get("chapter") != ch and not cs.start(c, ch):
    sys.exit(ch + " NOT STARTED")
if hasattr(cs, 'past_scenes'):
    cs.past_scenes(c, 30)
else:
    time.sleep(6); lua(c, "if coop8_event_running(os.clock()) then coop8_skip_scene('bot') end return 1"); time.sleep(4)
LIST = """local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {} local function walk(f, d) while f do local n = tostring(f:call("get_Name")) if n:find(ROOM_PAT) and not f:call("get_Active") then o[#o + 1] = n end if d < 9 then walk(f:call("get_Child"), d + 1) end f = f:call("get_Next") end end
walk(sc:call("get_FirstFolder"), 0) return table.concat(o, "\\n")"""
found = {}


def read():
    for l in lua(c, snip("_slot_kinds.lua")).splitlines():
        if l.startswith("K "):
            found.setdefault(l.split(" | ")[0], l)


read()
for pat in pats:
    names = sorted(set(lua(c, f'ROOM_PAT = "{pat}" ' + LIST).splitlines()))
    print(pat, len(names), "rooms to load", flush=True)
    for i in range(0, len(names), 8):
        for n in names[i:i + 8]:
            lua(c, 'ROOM_PAT = "^' + n.replace("-", "%-") + '$" ' + snip("_rooms.lua"))
        time.sleep(3.5); read()
        # (put away again: 64 of the factory's rooms at once ran the graphics card out of room, 2026-12-23: re8+0x4bd00b6)
        for n in names[i:i + 8]:
            lua(c, 'ROOM_OFF = true ROOM_PAT = "^' + n.replace("-", "%-") + '$" ' + snip("_rooms.lua") + "")
        time.sleep(1.5)
        if cs.state(c).get("chapter") != ch:
            print("the chapter is gone"); break
open(f"results/soft/kinds_{ch}.txt", "w", encoding="utf-8").write("\n".join(found.values()) + "\n")
print("==", ch, len(found), "slots")
for l in sorted(found.values()):
    f = [x.strip() for x in l.split(" |")]
    print(f[0][2:].strip(), "|", f[1].split("<Dynamic")[0], "|", f[2], "| saves:", f[4], "|", f[-1], "|", "Success" if "Success" in f[5].split(",") else "", "Remove" if "RemoveItem" in f[5] else "")
