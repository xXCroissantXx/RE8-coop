"""t_rose_items.py (dev test, two games; starts Chapter10_1 in both): things lying about in Shadows of Rose. Supplies picked up in
A are gone in B; a key item goes to both bags and out of B's world; a flask stays each player's own (weapon
parts: t_rose_items.lua, the rule alone). The pick-up is the game's own (InteractItemGet.SetForceInteract), from beside the thing.
    python -I t_rose_items.py [here]"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch10_start as cs  # noqa: E402
import start_pair as sp  # noqa: E402
from hwlib import lua  # noqa: E402

bad = []


def check(what, ok, info=""):
    print(("PASS " if ok else "FAIL ") + what + (" | " + str(info)[:260] if info != "" else ""), flush=True)
    if not ok:
        bad.append(what)
    return ok


LIST = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local o = {}
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('app.Spawn.ItemSpawnInfo'))) or {}) do
  local go = c:call('get_GameObject') local n = go:call('get_Name') local f = go:call('get_Folder'):call('get_Name')
  if not n:find('Drop_%d') then local p = go:call('get_Transform'):call('get_Position')
    o[#o+1] = string.format('%s/%s %s %s %s %.2f %.2f %.2f', f, n, tostring(c:call('get_isSpawned')), tostring(c:call('get_isCompleted')), tostring(c:call('get_spawnItemId')), p.x, p.y, p.z) end
end return table.concat(o, string.char(10))"""
BAG = """local im = sdk.get_managed_singleton('app.InventoryManager') local inv = im:call('get_activeInventory') local l = inv:call('get_items') local o = {}
for i = 0, l:call('get_Count') - 1 do local w = l:call('get_Item', i):call('get_work') o[#o+1] = w:get_field('ItemID') .. 'x' .. w:get_field('StackSize') end return table.concat(o, ' ')"""
GO = """local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')
pl:call('get_Transform'):call('set_Position', Vector3f.new(%f, %f, %f)) return 1"""
PRESS = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') local best, bd = nil, 1.0
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('app.InteractItemGet'))) or {}) do
  local p = c:call('get_GameObject'):call('get_Transform'):call('get_Position')
  local d = (p.x-(%f))^2 + (p.y-(%f))^2 + (p.z-(%f))^2 if d < bd then best, bd = c, d end end
if not best then return 'nothing there' end return tostring(pcall(best.call, best, 'SetForceInteract', pl))"""


def things(c):
    out = {}
    for l in lua(c, LIST).splitlines():
        w = l.split()
        if len(w) == 7:
            out[w[0]] = {"out": w[1] == "true", "done": w[2] == "true", "item": w[3], "p": tuple(float(v) for v in w[4:])}
    return out


def bag(c):
    return dict((w.split("x")[0], int(w.split("x")[1])) for w in lua(c, BAG).split() if "x" in w and w[0].isdigit())


if "here" not in sys.argv:
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    for c in "AB":
        cs.start(c, "Chapter10_1")
FREE = "return tostring(coop8_in_play() and not coop8_event_running(os.clock()) and coop8_play_for(os.clock()) > 6)"
end = time.time() + 90
while time.time() < end and not all("true" in lua(c, FREE) for c in "AB"):         # (the chapter's opening scene holds the player)
    time.sleep(1)
base = sp.save_state() if hasattr(sp, "save_state") else None
ab = things("A"), things("B")
print("placements", len(ab[0]), len(ab[1]), "linked", lua("A", "return tostring(coop8_friend_pos(os.clock()) ~= nil)"), flush=True)
check("the same placements in both", set(ab[0]) == set(ab[1]), len(ab[0]))


def pick(part, name, want_b, want_key=None):
    ids = [i for i in ab[0] if part in i and not things("A")[i]["done"]]
    if not ids:
        check(name + ": found", False); return
    for i in ids[:5]:               # (the game doesn't put every place's thing out: the next one then, if neither game has it)
        p = ab[0][i]["p"]
        for c in "AB":
            lua(c, GO % (p[0], p[1] + 0.3, p[2]))
        end = time.time() + 20      # (the area round it loads after the warp)
        while time.time() < end and not (things("A")[i]["out"] and things("B")[i]["out"]):
            time.sleep(0.5)
            for c in "AB":
                lua(c, GO % (p[0], p[1] + 0.3, p[2]))
        a, b = things("A")[i], things("B")[i]
        if a["out"] or b["out"]:
            break
        print("  in neither game:", i, flush=True)
    if not check(name + ": out in both", a["out"] and b["out"], (i, a, b)):
        return
    before = bag("B")
    time.sleep(1)
    r = lua("A", PRESS % p)
    time.sleep(1.5)
    if "shots" in sys.argv:
        subprocess.run([sys.executable, "-I", "winshot.py", "A", "item_%s.png" % part, "0.5"], cwd=HERE, capture_output=True)
    if "true" in lua("A", "return tostring(sdk.get_managed_singleton('app.GUIManager'):call('get_isEnableDetailSearchFlow'))"):
        subprocess.run([sys.executable, "-I", "botkeys.py", "A", "seq", "wait:1", "rclick:0.5:0.6", "wait:1"], cwd=HERE, capture_output=True)   # (its close-up: Close)
    end = time.time() + 14
    while time.time() < end:
        a, b = things("A")[i], things("B")[i]
        if a["done"] and (b["done"] or not want_b) and (want_key is None or (a["item"] in bag("B")) == want_key):
            break
        time.sleep(1)
    if not want_b:
        time.sleep(3)
        b = things("B")[i]
    check(name + ": picked up in A", a["done"], (r.strip(), i))
    check(name + (": gone in B" if want_b else ": still there for B"), b["done"] == want_b, b)
    after = bag("B")
    if want_key is None:
        check(name + ": B's bag unchanged", before == after, (before, after))
    else:
        check(name + ": in B's bag too", (a["item"] in after) == want_key, after)


pick("SpawnInfo_HandGun_Bullet", "handgun bullets", True)
pick("SpawnInfo_Material_Herb", "a herb", True)
pick("SpawnInfo_ReinforcementShard1", "a flask", False)
pick("SpawnInfo_MaskBCh10", "the Silver Mask", True, True)
for c in "AB":
    n = lua(c, "return tostring(coop8_enemies ~= nil)")
    check("scripts alive in " + c, n.strip() == "true")
print("TRI %d bad" % len(bad), "== PASS" if not bad else bad)
