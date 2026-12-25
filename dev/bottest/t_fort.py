"""t_fort.py (dev test, two linked games in the village hub, standing at the stronghold: main_pair.py Chapter2_6, sh_hub.py 1100, the fort's strand on):
the stronghold (c02_6_SideAdvBranchCastle).     python -I -u -X utf8 t_fort.py gate
gate: each player pulls one of the two levers above the gate; it must open in both games and both levers must end pulled in both"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
PASS = [0, 0]


def check(what, ok, more=""):
    PASS[0 if ok else 1] += 1
    print(("PASS " if ok else "FAIL ") + what, more, flush=True)


def gate_state(c):
    out = {}
    for l in lua(c, snip("fort_gate.lua")).split("\n"):
        k, _, v = l.rpartition(" ") if not l.endswith(" ") else l.strip().rpartition(" ")
        if k and not v.endswith(("_PS", "_PE")):
            out[k.split("@")[0]] = v.strip()
    return out


def press(c, key):
    return lua(c, f"PR_DO = '{key}' " + snip("_press.lua").replace("if PR_DO then return", "local d = PR_DO PR_DO = nil if d then return"))


def gate():
    L, R = "sm80_354_Lever_00_On_L@160.8,1.5,38.3", "sm80_354_Lever_00_On_R@160.7,1.6,44.1"
    lua("A", "return B.warp(161.6, 1.7, 38.3)"); lua("B", "return B.warp(161.6, 1.7, 44.1)")
    time.sleep(4)
    print("before", gate_state("A"))
    print("A pulls the left one:", press("A", L)); time.sleep(6)
    a, b = gate_state("A"), gate_state("B"); print("  A", a); print("  B", b, flush=True)
    check("the left lever is pulled in both games", a.get("sm80_354_Lever_00_On_L") == b.get("sm80_354_Lever_00_On_L") != "InteractCheck")
    check("one half is still shut, in both", all(g.get("sm80_285_CastleDoorShutter_00_Open") == "Closed" for g in (a, b)))
    print("B pulls the right one:", press("B", R)); time.sleep(12)
    a, b = gate_state("A"), gate_state("B"); print("  A", a); print("  B", b, flush=True)
    check("the same state of every part in both games", a == b, str({k: (a.get(k), b.get(k)) for k in a if a.get(k) != b.get(k)}))
    for k in ("sm80_285_CastleDoorShutter_00_Open", "sm80_285_CastleDoorShutter_01_Open"):
        check(f"{k} is up in both", "Open" in a.get(k, "") and "Open" in b.get(k, ""), f"{a.get(k)} / {b.get(k)}")


EN = """local r = {} for id, e in pairs(coop8_enemies.tracked) do if id:find(FT_PAT, 1, true) then
    local al, x, y, z, hp = coop8_alive(e.go), 0, 0, 0, '?'
    if al then local p = e.go:call('get_Transform'):call('get_Position') x, y, z = p.x, p.y, p.z
        hp = e.dc and select(2, pcall(function() return string.format('%.0f', e.dc:call('get_hitPoint')) end)) end
    r[#r + 1] = string.format('%s %s %s %.1f %.1f %.1f', id:match('[^/]+$'), e.dead and 'dead' or 'up', tostring(hp):sub(1, 9):gsub(' ', '_'), x, y, z) end end
return table.concat(r, '\\n')"""


def enemies(c, pat="BranchCastle"):
    out = {}
    for l in lua(c, f"FT_PAT = '{pat}' " + EN).split("\n"):
        p = l.split()
        if len(p) == 6 and float(p[4]) > -90:          # (-100: parked, not out)
            out[p[0]] = (p[1], p[2], *map(float, p[3:]))
    return out


def step(c):
    return lua(c, "return tostring(coop8_story_flows().c02_6_SideAdvBranchCastle)")


def fight():
    """both walk into the hall; the lycans that come out are killed in turn, one by A, one by B, till the strand is past the fight"""
    for i, c in enumerate("AB"):
        lua(c, f"return B.warp({175.65 + i}, 2.4, -32.3)")
    t0, turn, killed, seen = time.time(), 0, [], {}
    while time.time() - t0 < 80:
        a, b = enemies("A"), enemies("B")
        for k in set(a) | set(b):
            if k not in seen:
                seen[k] = time.time()
                print(f"  {time.time() - t0:.0f}s out: {k} A {a.get(k)} B {b.get(k)}", flush=True)
        for k in sorted(seen):
            if k not in killed and time.time() - seen[k] > 6 and a.get(k, ("",))[0] == "up" == b.get(k, ("",))[0]:
                c = "AB"[turn % 2]; turn += 1; killed.append(k)
                lua(c, f"for id, e in pairs(coop8_enemies.tracked) do if id:sub(-{len(k)}) == '{k}' then e.dc:call('addManualDamage(via.GameObject, System.Single)', B.player(), 100000.0) end end return 1")
                time.sleep(2.5)
                a, b = enemies("A"), enemies("B")
                gone = lambda s: k not in s or s[k][0] == "dead"
                check(f"{k} killed by {c} is dead in both", gone(a) and gone(b), f"A {a.get(k)} B {b.get(k)}; step {step('A')}/{step('B')}")
        time.sleep(1)
        if step("A") == step("B") == "650" and len(killed) and all(v[0] == "dead" for v in list(a.values()) + list(b.values())):
            break
    print("  steps", step("A"), step("B"), "killed", killed)
    check("lycans came out and were fought", len(killed) > 0)


def pos(c):
    r = lua(c, "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.1f %.1f %.1f %s',p.x,p.y,p.z,tostring(coop8_event_running(os.clock())))").split()
    return (*map(float, r[:3]), r[3])


ZIP = "FN_AT = {169.5, 5.1, -46.4} FN_R = 5 FI_DO = %s "


def ride(c, secs=12):
    print(" ", c, "presses:", lua(c, ZIP % 1 + snip("fort_int.lua")).split("\n")[-1])
    path, t0 = [], time.time()
    while time.time() - t0 < secs:
        path.append((round(time.time() - t0, 1), {k: pos(k) for k in "AB"}))
        time.sleep(.6)
    return path


def zipline():
    """one player rides the hall's zip line, then the other; neither may be dragged along, both must arrive"""
    for i, c in enumerate("AB"):
        lua(c, f"return B.warp({168.6 - i}, 5.4, {-47.2 - i})")
    time.sleep(3)
    for c in "AB":
        o = "B" if c == "A" else "A"
        was = pos(o)
        p = ride(c)
        for t, v in p[::3]:
            print("   ", t, v, flush=True)
        a = p[-1][1]
        check(f"{c} rode the zip line to its far end", a[c][2] > -30 and a[c][3] == "false", str(a[c]))
        check(f"{o} was left where it stood", abs(a[o][0] - was[0]) + abs(a[o][2] - was[2]) < 5, f"{was} -> {a[o]}")


def under():
    """A goes down alone through the story's own triggers to the lower level (600 -> 800: the boss's); B's story must come along, then B follows"""
    for x, y, z, want in ((175.28, 9.3, -58.06, "650"), (172.99, -4.2, -59.22, "700"), (160.79, -8.0, -45.27, "750"), (165.7, -18.7, -5.1, "800")):
        lua("A", f"return B.warp({x}, {y}, {z})")
        t0 = time.time()
        while time.time() - t0 < 14 and step("A") != want:
            time.sleep(.5)
        ta = time.time() - t0
        while time.time() - t0 < 20 and step("B") != step("A"):
            time.sleep(.5)
        check(f"the strand reached {want} by A's trigger, and in B's game", step("A") == step("B") == want, f"{step('A')}/{step('B')} after {ta:.0f} s; A at {pos('A')}")
    lua("B", "return B.warp(167.2, -18.7, -5.1)")
    time.sleep(6)
    a, b = enemies("A", "/em1"), enemies("B", "/em1")
    print("  A", a); print("  B", b)
    check("the same enemies are out", set(a) == set(b), str(set(a) ^ set(b)))


LOOK = """local o, sc = {}, sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('via.behaviortree.BehaviorTree')))) do pcall(function()
    local n = c:call('get_GameObject'):call('get_Name')
    if (n == 'FlashBackEvent' or n == 'BranchCastleGeekEvent' or n == 'sm80_300_Shutter_00_Open' or n == 'sm80_076_VillageTV_00_Event2') and c:get_type_definition():get_name() == 'BehaviorTree' then
        o[#o + 1] = n:gsub('^sm80_%d+_', ''):sub(1, 14) .. '=' .. tostring(c:call('getCurrentNodeName', 0)):gsub(' ', '_') end end) end
for _, t in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('app.Spawn.ItemSpawnInfo')) or {}) or {}) do pcall(function()
    if t:call('get_GameObject'):call('get_Name') == 'SpawnInfo_GeekBodyDonation_Body_001' then o[#o + 1] = 'flask=' .. (t:call('get_isCompleted') and 'taken' or t:call('get_spawnInstance') and 'lies' or 'far') end end) end
table.sort(o)
local s = {} for _, n in ipairs(coop8_running_scene_names()) do s[#s + 1] = tostring(n) end
o[#o + 1] = 'scene=' .. table.concat(s, '+') .. ' step=' .. tostring(coop8_story_flows().c02_6_SideAdvBranchCastle)
return table.concat(o, ' ')"""


def watch(secs, until=None):
    """both games' part of the end chain, each change printed -> the last look"""
    t0, last = time.time(), {}
    while time.time() - t0 < secs:
        for c in "AB":
            v = lua(c, LOOK)
            if v != last.get(c):
                print(f"   {time.time() - t0:5.1f} {c} {v}", flush=True); last[c] = v
        if until and until(last):
            break
        time.sleep(.5)
    return last


def flask(who="A"):
    """one player takes the flask in the cell: the flashback, Heisenberg's scene and the gate must go on in both; then the other takes theirs"""
    o = "B" if who == "A" else "A"
    print("before", watch(1))
    print(who, "takes it:", lua(who, "FF_TAKE = true " + snip("fort_flask.lua")).split("\n")[-1])
    opened = lambda l: all("Shutter_00_Ope=Open" in l.get(c, "") and "step=1100" in l[c] and "scene= " in l[c] for c in "AB")
    l = watch(80, opened)
    check("the gate is up and the strand on, in both", opened(l), str(l))
    check("the TV is off again, in both", all("VillageTV_00_E=End" in l.get(c, "") for c in "AB"), str(l))


def door(who="A"):
    """the scripted double door into the hall (sm81_119): one pushes it, the other must see it, stay where they stand, and be able to go through"""
    o = "B" if who == "A" else "A"
    D = snip("fort_door.lua")
    lua(who, "return B.warp(175.1, 2.5, 16.9)"); lua(o, "return B.warp(176.4, 2.5, 18.5)"); time.sleep(6)
    check("the story's trigger before the door was met (300 -> 400), in both", step("A") == step("B") == "400", f"{step('A')}/{step('B')}")
    lua(who, "return B.warp(175.2, 3.5, 12.4)"); lua(o, "return B.warp(177.6, 3.5, 14.6)"); time.sleep(4)
    print("before", {c: lua(c, D) for c in "AB"})
    was = pos(o)
    print(who, lua(who, "FD_PUSH = 'Front' " + D))
    t0, last, jacked = time.time(), {}, False
    while time.time() - t0 < 16:
        for c in (who, o):
            v = lua(c, D)
            if v != last.get(c):
                print(f"  {time.time() - t0:4.1f} {c} {v}", flush=True); last[c] = v
        jacked = jacked or "jacked=true" in last[o]
        time.sleep(.4)
    now = pos(o)
    check(f"{o}'s player was never taken or moved", not jacked and abs(now[0] - was[0]) + abs(now[2] - was[2]) < 1.5, f"{was} -> {now}")
    check("both leaves are unlocked in both", all("locked" not in last[c] for c in "AB"), str(last))
    check(f"{who} went through", pos(who)[2] < 10, str(pos(who)))
    # (its event takes the player through, 2.8 m: each player's own, coop8_gimmicks.lua's "passage")
    lua(o, "return B.warp(175.2, 3.5, 12.4)"); time.sleep(3)
    print(o, lua(o, "FD_PUSH = 'Front' " + D)); time.sleep(12)
    check(f"{o} can open it too and gets through", pos(o)[2] < 10 and "logic=End" in lua(o, D), lua(o, D))


def hall():
    """the way through the hall, both together: the same lycans must come out in both games at every step, and each kill must count in both"""
    turn, dead = 0, set()
    for x, y, z in ((175.1, 6.7, 0.1), (175.3, 2.6, -8), (175.3, 2.6, -16), (175.3, 2.6, -24), (175.65, 2.6, -32.3)):
        for i, c in enumerate("AB"):
            lua(c, f"return B.warp({x + i}, {y}, {z})")
        time.sleep(9)
        a, b = enemies("A"), enemies("B")
        print(f"  z {z}: step {step('A')}/{step('B')}, A {sorted(a)} B {sorted(b)}", flush=True)
        check(f"the same lycans are out at z {z}", set(a) == set(b), str(sorted(set(a) ^ set(b))))
        for k in sorted(set(a) & set(b) - dead):
            if a[k][0] == "up" == b[k][0]:
                c = "AB"[turn % 2]; turn += 1; dead.add(k)
                lua(c, f"for id, e in pairs(coop8_enemies.tracked) do if id:sub(-{len(k)}) == '{k}' then e.dc:call('addManualDamage(via.GameObject, System.Single)', B.player(), 100000.0) end end return 1")
                time.sleep(2)
                a2, b2 = enemies("A"), enemies("B")
                gone = lambda s: k not in s or s[k][0] == "dead"
                check(f"  {k} killed by {c} is dead in both", gone(a2) and gone(b2), f"A {a2.get(k)} B {b2.get(k)}")
    check("lycans came out", turn > 0, turn)


def out():
    """the boss beaten: on to the cell (A far up in the hall), B alone sets the steps off and takes the flask; then out through the gate"""
    t0 = time.time()
    while time.time() - t0 < 30 and not step("A") == step("B") == "900":
        time.sleep(1)
    check("the boss's death moved the strand on in both", step("A") == step("B") == "900", f"{step('A')}/{step('B')}")
    lua("A", "return B.warp(175.65, 2.6, -32.3)"); time.sleep(4)
    for x, y, z, want in ((163.54, -19.3, 12.58, "950"), (172.48, -19.1, 27.48, "1000")):
        lua("B", f"return B.warp({x}, {y}, {z})"); time.sleep(7)
        check(f"B alone set off {want}, in both", step("A") == step("B") == want, f"{step('A')}/{step('B')}")
    lua("B", "return B.warp(152.7, -27.4, 36.7)"); time.sleep(6)
    flask("B")
    print("  A", pos("A"), "B", pos("B"))


if __name__ == "__main__":
    globals()[sys.argv[1]]()
    print(f"FORT {sys.argv[1]}: {PASS[0]}/{sum(PASS)}")
