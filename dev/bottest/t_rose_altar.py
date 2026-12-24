"""t_rose_altar.py (dev test, two linked games in Rose's castle, its main hall loaded: ch10_pair.py Chapter10_1): the altar with the three
masks, shared out: A opens it and places one, B places the next, A the last, B takes the crystal. Each is there in both games, the masks leave
both bags, and nobody's camera or bag opens for the other's press. Fresh games each time: the altar and the masks are put back
first, but not what the save record says of them (a second run in the same games fails at the hall loaded again: 2026-12-24).
    python -I t_rose_altar.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, ROWS  # noqa: E402
from t_rose_items_bag import bag  # noqa: E402
NOW, SET = snip("_altar_now.lua"), snip("_altar_set.lua")
MASK = {"A": "4184743477", "B": "298520404", "C": "2809339309"}       # what each slot wants
SPOT = {"A": (-60.6, -8.8, -25.9), "B": (-59.4, -8.8, -26.4)}
CAM = """local c = sdk.get_primary_camera():call('get_GameObject'):call('get_Transform'):call('get_Position') local p = B.player():call('get_Transform'):call('get_Position')
return string.format('%.2f', math.sqrt((c.x-p.x)^2 + (c.y-p.y-1.5)^2 + (c.z-p.z)^2))"""
seen = {"A": [], "B": []}


def look(c):
    t = lua(c, NOW)
    out = dict(w.split("=", 1) for w in t.split() if "=" in w)
    out["raw"], out["open"] = t, [w[:-1] for w in t.split() if w.endswith("+")]
    if not seen[c] or seen[c][-1] != t:
        seen[c].append(t)
    return out


def until(f, s):
    end = time.time() + s
    while time.time() < end:
        now = {c: look(c) for c in "AB"}
        if f(now):
            return now, True
        time.sleep(.1)
    return now, False


def press(c, k):
    lua(c, f'ALTAR_PRESS = "{k}" return 1'); look(c)


for c in "AB":
    lua(c, 'ROOM_PAT = "^st21_01[67]_MainHall" ' + snip("_rooms.lua")); lua(c, "return B.warp(%s, %s, %s)" % SPOT[c]); lua(c, snip("vpad.lua"))
end = time.time() + 20
while time.time() < end and any("case=" not in lua(c, NOW) for c in "AB"):
    time.sleep(.5)
# back to untouched in both, neither telling the other meanwhile
QUIET = "ALTAR_SAY = ALTAR_SAY or coop8_rose_altar_say coop8_rose_altar_say = function() return nil end return 1"
LOUD = "if coop8_rose.altar_forget then coop8_rose.altar_forget() end coop8_rose_altar_say, ALTAR_SAY = ALTAR_SAY, nil return 1"
for c in "AB":
    lua(c, QUIET)
time.sleep(.6)
for c in "AB":
    lua(c, "if coop8_rose.altar_forget then coop8_rose.altar_forget() end return 1")
for nodes in ('A = "None", B = "None", C = "None"', 'Case = "Init"'):
    for c in "AB":
        lua(c, "ALTAR_SET = { " + nodes + " } " + SET)
    time.sleep(.6)
for c in "AB":
    lua(c, LOUD)
have = bag("A")
for i in MASK.values():
    if i not in have:
        lua("A", f"coop8_bag_jobs.altar_test = function() coop8_bag_jobs.altar_test = nil sdk.get_managed_singleton('app.InventoryManager'):call('createAndAddItem', {i}, 1, 0, 0) end return 1"); time.sleep(.6)
end = time.time() + 12
while time.time() < end and any(i not in bag(c) for c in "AB" for i in MASK.values()):
    time.sleep(.5)
now, ok = until(lambda n: all(n[c].get("case") == "Init" and "Shard" in n[c]["open"] for c in "AB"), 8)
if not check("the altar untouched in both, the masks in both bags", ok and all(i in bag(c) for c in "AB" for i in MASK.values()), {c: now[c]["raw"] for c in "AB"}):
    sys.exit(1)
cam = {c: float(lua(c, CAM)) for c in "AB"}
for c in "AB":
    seen[c].clear()

press("A", "Shard"); until(lambda n: n["A"]["case"] == "InitMessage", 5); lua("A", "return tostring(vpress('Decide', 4))")
now, ok = until(lambda n: all(n[c]["case"] == "AllSuccessCheck" and {"A", "B", "C"} <= set(n[c]["open"]) for c in "AB"), 10)
check("A opened it: open in both", ok, now["B"]["raw"])


def place(c, k):
    down = [i for i in bag(c) if i in MASK.values()].index(MASK[k])       # (the bag lists them as they were picked up)
    o = "AB".replace(c, "")
    press(c, k); until(lambda n: n[c]["Mask" + k] == "ItemUseCheck", 5); time.sleep(.9)
    check(f"{o}'s camera stays with its player while {c} chooses", float(lua(o, CAM)) < cam[o] + 1.5, lua(o, CAM))
    for _ in range(down):
        lua(c, "return tostring(vpress('LeftDown', 3))"); time.sleep(.5)
    lua(c, "return tostring(vpress('Decide', 4))")
    now, ok = until(lambda n: all(n[x]["Mask" + k] in ("End", "EndFromSave") for x in "AB"), 14)
    check(f"{c} placed mask {k}: there in both", ok, now[o]["raw"])
    end = time.time() + 6
    while time.time() < end and any(MASK[k] in bag(x) for x in "AB"):
        time.sleep(.3)
    check("... and out of both bags", not any(MASK[k] in bag(x) for x in "AB"), {x: sorted(bag(x)) for x in "AB"})


place("A", "A")
# what the game would save: the same in both, and the hall loaded again from that record still has the mask. (Our player stands in it, so
# the game brings it back at once: a tree loaded with a mask starts at EndFromSave, the save's own state, and goes to End.)
REC, OFF, ON = snip("_altar_rec.lua"), snip("_rooms_off.lua"), snip("_rooms.lua")
until(lambda n: n["B"]["MaskA"] == "End", 6)
rec = {c: dict(w.split("=") for w in lua(c, REC).split()) for c in "AB"}
check("the friend's game would save the same altar", all(rec["A"][k] == rec["B"][k] != "0" for k in ("Case", "A")), rec)
lua("B", QUIET); lua("B", "coop8_rose.altar_forget() return 1")            # (nothing left to put it right with)
PAT, off = 'ROOM_PAT = "^st21_01[67]_MainHall" ', []
# (the slot's object itself, kept: gone afterwards = the hall really was loaded again, however short the moment was. 2026-12-23: it came
# back between two of the looks below, 0.1 s apart, and the check failed with everything right.)
lua("B", """local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
HALL_OLD = sc:call("findGameObject(System.String)", "sm90_116_MaskA_00") return tostring(HALL_OLD ~= nil and coop8_alive(HALL_OLD))""")
unloaded = lua("B", PAT + OFF)
end = time.time() + 5
while time.time() < end:
    t = lua("B", NOW)
    if not off or off[-1] != t:
        off.append(t)
    time.sleep(.1)
lua("B", PAT + ON)
now, ok = until(lambda n: n["B"].get("case") == "AllSuccessCheck" and n["B"].get("MaskA") == "End", 10)
gone = lua("B", "return tostring(HALL_OLD ~= nil and not coop8_alive(HALL_OLD))") == "true"
check("B's hall loaded again: open, mask A in it", ok and gone, f"the old one gone: {gone}; {unloaded}; {off}")
lua("B", LOUD)
place("B", "B")
place("A", "C")
now, ok = until(lambda n: all(n[c]["case"] == "EndItemUse" and "Shard" in n[c]["open"] for c in "AB"), 14)
check("all three: the crystal can be taken in both", ok, {c: now[c]["raw"] for c in "AB"})
press("B", "Shard")
now, ok = until(lambda n: all(n[c]["case"] == "AllEnd" for c in "AB"), 8)
check("B took it: taken in both", ok, {c: now[c]["raw"] for c in "AB"})
theirs = {"A": ["MaskB"], "B": ["MaskA", "MaskC"]}
over = [(c, t) for c in "AB" for t in seen[c] for m in theirs[c] for s in ("CameraZoom", "ItemUseCheck") if f"{m}={s}" in t]
check("no slot zoomed or asked in the other's game", not over, over[:2])
time.sleep(1.5)
check("both cameras with their players at the end", all(float(lua(c, CAM)) < cam[c] + 1.5 for c in "AB"), {c: lua(c, CAM) for c in "AB"})
print("PASS" if all(ROWS) else "FAIL", f"{sum(ROWS)}/{len(ROWS)}")
