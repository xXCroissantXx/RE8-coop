"""t_slot.py (dev test, two linked games: main_pair.py <chapter> first): a place that takes items (any app.ItemUseCheckParam), used the
player's way: pressed, the item picked on the game's own screen. Its items are shared out: the first by A, the next by B, and so on. After
each: the same in both games, the item out of both bags, and nobody's bag opened by the other's press.
    python -I t_slot.py <name pattern> x y z [first=A|B] [on]        (on: that part of the world is switched on first, when the story hasn't yet)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, ROWS  # noqa: E402
PAT, SPOT = sys.argv[1], [float(v) for v in sys.argv[2:5]]
OPT = sys.argv[5:]
SPREAD = next((float(o[7:]) for o in OPT if o.startswith("spread=")), .5)    # (how far apart they stand)
FIRST = next((o[-1] for o in OPT if o.startswith("first=")), "A")
READ = f'SLOT_PAT = "{PAT}" ' + snip("_slots.lua")
KEYS = """local im = sdk.get_managed_singleton('app.InventoryManager') local l = im:call('get_activeInventory'):call('get_items') local o = {}
for i = 0, l:call('get_Count') - 1 do local w = l:call('get_Item', i):call('get_work') if w:get_field('ItemCategoryHash') == 290592539 then o[#o+1] = tostring(w:get_field('ItemID')) end end return table.concat(o, ' ')"""
GUI = "local g = sdk.get_managed_singleton('app.GUIManager') return tostring(g:call('isExclusiveMode'))"
WHERE = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f %s', p.x, p.y, p.z, tostring(coop8_event_running(os.clock())))"
where = lambda c: lua(c, WHERE).split()
moved = lambda a, b: max(abs(float(a[i]) - float(b[i])) for i in (0, 2))
keys = lambda c: lua(c, KEYS).split()


def key(i):                # (without its height: a mask's statue rises once it has its mask)
    n, at = i.rsplit("@", 1); x, _, z = at.split(","); return f"{n}@{float(x):.0f},{float(z):.0f}"


def slots(c, press=None):
    r = lua(c, (f'SLOT_PRESS = "{press}" ' if press else "") + READ)
    out = {}
    for l in r.splitlines():
        if l.startswith("S "):
            f = [x.strip() for x in l[2:].split(" | ")]
            out[key(f[0])] = {"id": f[0], "state": f[2], "items": [tuple(i.split("->")) for i in f[3].split(",") if "->" in i], "opens": f[4].split(","), "prog": f[5], "raw": l}
    return out, r


def one(c, sid, press=None):            # (this slot, though it moved a little)
    now = slots(c)[0]
    if sid in now:
        return now[sid]
    n, at = sid.rsplit("@", 1); x, z = map(float, at.split(","))
    near = [(abs(float(k.rsplit("@", 1)[1].split(",")[0]) - x) + abs(float(k.rsplit("@", 1)[1].split(",")[1]) - z), k) for k in now if k.startswith(n + "@")]
    return now[min(near)[1]] if near and min(near)[0] < 3 else None


def until(f, s):
    end = time.time() + s
    while time.time() < end:
        r = f()
        if r:
            return r
        time.sleep(.15)
    return f()


for i, c in enumerate("AB"):
    lua(c, snip("vpad.lua")); lua(c, "return B.warp(%f, %f, %f)" % (SPOT[0] + SPREAD * i, SPOT[1], SPOT[2]))
time.sleep(4)
KEEPS = "keeps" in OPT                    # (keeps: a tool, still in the bag after)
ROOM = next((o[5:] for o in OPT if o.startswith("room=")), None)          # (room=^st11_007_: its rooms loaded first)
if ROOM == "auto":                       # (room=auto: the room slot_list.py found it in, by its place)
    import glob, re
    ROOM = None
    for l in (l for f in glob.glob(dirname(abspath(__file__)) + "/results/soft/kinds_*.txt") for l in open(f, encoding="utf-8")):
        m = re.match(r"K \S+@(\S+),(\S+),(\S+) \|.*?in:(\w+)", l)
        if m and sum(abs(float(m.group(i + 1)) - SPOT[i]) for i in range(3)) < 6:
            ROOM = "^" + m.group(4)[:8]          # (st15_061: its folder, then what is in it)
    print("room", ROOM)
for n in range(2 if ROOM else 0):
    for c in "AB":
        lua(c, f'ROOM_PAT = "{ROOM}" ' + snip("_rooms.lua"))
    time.sleep(6 - 2 * n)
if "on" in OPT:
    for c in "AB":
        print(c, "on:", lua(c, f'SLOT_ON = "{PAT}" ' + snip("_slot_on.lua")))
    time.sleep(3)
if "reset" in OPT:                       # (its progress back to 0, both looking again, nobody told)
    for c in "AB":
        lua(c, f'SLOT_ON = "{PAT}" ' + snip("_slot_reset.lua"))
    time.sleep(1)
NODE = next((o[5:] for o in OPT if o.startswith("node=")), None)          # (node=InteractCheck: ready to be used, when the story hasn't made it so)
if NODE:
    for c in "AB":
        lua(c, f'SLOT_NODE, SLOT_ON = "{NODE}", "{PAT}" ' + snip("_slot_node.lua"))
    time.sleep(2)
s = {c: slots(c)[0] for c in "AB"}
if not check("the same slots in both games", s["A"] and sorted(s["A"]) == sorted(s["B"]), {c: list(s[c]) for c in "AB"}):
    print(slots("A")[1][:600]); sys.exit(1)
who, ONE = FIRST, "one" in OPT          # (one: all of it by the same player, one after the other)
s = {c: slots(c)[0] for c in "AB"}
for sid in sorted(s["A"]) if "lib" not in OPT else ():          # (lib: another test uses its parts)
    print("--", s["A"][sid]["raw"][:420])
    for item, to in s["A"][sid]["items"]:
        o = "B" if who == "A" else "A"
        if item not in keys(who):
            lua(who, f"coop8_bag_jobs.slot_test = function() coop8_bag_jobs.slot_test = nil sdk.get_managed_singleton('app.InventoryManager'):call('createAndAddItem', {item}, 1, 0, 0) end return 1")
        got = until(lambda: all(item in keys(c) for c in "AB"), 14)
        check(f"item {item} in both bags", got, {c: keys(c) for c in "AB"})
        before, stood = {c: slots(c)[0][sid] for c in "AB"}, where(o)
        mine = keys(who); mine = ([mine.index(item)] if item in mine else []) + [n for n in range(len(mine)) if mine[n] != item]
        other, opened = [], False
        for n in (mine or [0]):          # (the game's list has its own order: the wrong item is only refused, the next is tried)
            r = slots(who, press=before[who]["id"])[1]
            opened = until(lambda: lua(who, GUI) == "true", 8)
            other.append(lua(o, GUI))
            if not opened:
                break
            time.sleep(.9)
            for _ in range(n):
                lua(who, "return tostring(vpress('LeftDown', 3))"); time.sleep(.45)
            other.append(lua(o, GUI))
            lua(who, "return tostring(vpress('Decide', 4))"); time.sleep(.5)
            other.append(lua(o, GUI))
            until(lambda: lua(who, GUI) != "true", 5)
            now = until(lambda: (lambda x: x and x["state"] not in (before[who]["state"], "Fail", "Failed", "Cancel") or None)(one(who, sid)), 3)
            if now or item not in keys(who):
                time.sleep(1.5)
                if item not in keys(who) or (one(who, sid) or {}).get("state") != before[who]["state"]:
                    break
        if not check(f"{who} pressed it: their bag opened", opened, [l for l in r.splitlines() if "press" in l]):
            break
        used = True if KEEPS else until(lambda: item not in keys(who), 8)
        check(f"{who} used {item} (-> {to})", used, (one(who, sid) or {}).get("raw", "gone")[:300])
        check(f"{o}'s bag stayed shut", "true" not in other, other)
        same = until(lambda: (lambda a, b: a and b and a["prog"] == b["prog"] and a["state"] == b["state"] and b["state"] != before[o]["state"] or (a and b and a["prog"] == b["prog"] != before[o]["prog"] and a["state"] == b["state"]))(one("A", sid), one("B", sid)), 14)
        now = {c: one(c, sid) for c in "AB"}
        check("... the same in both games", same, {c: now[c] and (now[c]["state"], now[c]["prog"]) for c in "AB"})
        far = 0
        for _ in range(10):
            w = where(o); far = max(far, moved(w, stood)); time.sleep(.2)
        check(f"... and {o} stayed where they stood", far < .3, f"{far:.2f} m, {w}")
        if not KEEPS:
            check("... and out of both bags", until(lambda: not any(item in keys(c) for c in "AB"), 8), {c: keys(c) for c in "AB"})
        who = who if ONE else o
for c in "AB" if "lib" not in OPT else "":                          # (a puzzle the item opened: left again)
    for _ in range(3):
        lua(c, "return tostring(vpress('Cancel', 4))"); time.sleep(1.5)
if "lib" not in OPT:
    print("SLOT", PAT, f"{sum(ROWS)}/{len(ROWS)}")
