"""t_dolls.py (dev test, two games at Rose's c10_2_2_Main 310 or later, the fade cleared: dolls.sh): a diorama puzzle played by two. A doll put in by
one is taken out by the other, put in the wrong places, sorted out, solved; then the dolls are taken back. After each: the same in both games.
    python -I t_dolls.py <00|01|02>"""
import re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
PZ = sys.argv[1]
AT = {"00": ("-306.0", "-23.0", "12.6"), "01": ("-298.6", "-23.0", "-8.2"), "02": ("-311.4", "-23.0", "7.6")}[PZ]
sys.argv = [sys.argv[0], f"DollSetPoint%d+@.*Puzzle_{PZ}", *AT, "lib"]
import t_slot as t  # noqa: E402
from t_slot import lua, snip, until, keys, slots, check, ROWS  # noqa: E402
T0 = time.time()
def now(c):
    r = dict(x.split("=") for x in lua(c, f"DL_PAT='{PZ}' " + snip("_dolls.lua")).split() if "=" in x)
    return {k: re.sub(r"e$", "", v) for k, v in r.items()}
def same(): a, b = now("A"), now("B"); return a if a == b else None
def alike(what): check(what, until(same, 7), {c: now(c) for c in "AB"})
def give(c, i): lua(c, f"coop8_bag_jobs.slot_test = function() coop8_bag_jobs.slot_test = nil sdk.get_managed_singleton('app.InventoryManager'):call('createAndAddItem', {i}, 1, 0, 0) end return 1")
ids = lambda c: {v["id"].split("@")[0][-2:]: v["id"] for v in slots(c)[0].values()}
def put(c, place, i):
    o = "B" if c == "A" else "A"
    slots(c, press=ids(c)[place])
    if not check(f"{c} puts {i} at {place}: the bag opened", until(lambda: lua(c, t.GUI) == "true", 8)): return
    time.sleep(.9)
    for _ in range(keys(c).index(i)): lua(c, "return tostring(vpress('LeftDown', 3))"); time.sleep(.4)
    lua(c, "return tostring(vpress('Decide', 4))")
    until(lambda: i not in keys(c), 6); time.sleep(2.5)
    alike("... the same in both games"); check("... out of both bags", until(lambda: not any(i in keys(k) for k in "AB"), 6), {k: keys(k) for k in "AB"})
def take(c, d, i=None):
    was = {k: list(keys(k)) for k in "AB"}
    r = lua(c, f"DT_DOLL,DT_PUZ='{d}','Puzzle_{PZ}' " + snip("_doll_take.lua")); time.sleep(3)
    for _ in range(2):
        for k in "AB":
            if lua(k, t.GUI) == "true": lua(k, "return tostring(vpress('Decide', 4))")
        time.sleep(1)
    alike(f"{c} takes {d} out: gone in both games ({r[:12]})")
    check("... in both bags, once", until(lambda: all(len(keys(k)) == len(was[k]) + 1 and len(set(keys(k))) == len(keys(k)) for k in "AB"), 8), {k: keys(k) for k in "AB"})
start = now("A"); check("the puzzle is open in both games", same() and all(v.endswith("+") for k, v in start.items() if k[0] == "P"), {c: now(c) for c in "AB"})
items = [i for i, _ in list(slots("A")[0].values())[0]["items"]]
have = set(keys("A"))
for i in items:
    if i not in have: give("A", i); until(lambda: i in keys("B"), 8)
check("the dolls are in both bags", all(set(items) <= set(keys(c)) for c in "AB"), {c: keys(c) for c in "AB"})
places, who = sorted(k[1:] for k in start if k[0] == "P"), "BA"
doll = {}                                  # item -> its doll
for n, i in enumerate(items[:1]):
    put("B", places[0], i); d = [k for k, v in now("A").items() if k[0] == "D" and v != "DisAppear"]; doll[i] = "Doll" + d[0][1:] if d else None
    print("  ", i, "is", doll[i]); take("A", doll[i]); put("A", places[-1], i); take("B", doll[i])
import itertools                          # the right order: tried one after the other
done = False
for perm in itertools.permutations(items):
    if done or time.time() - T0 > 170: break
    for n, (p, i) in enumerate(zip(places, perm)):
        if now("A").get("P" + p, "").startswith("InterachCheck"): put(who[n % 2], p, i)
        d = [k for k, v in now("A").items() if k[0] == "D" and v.startswith("DollSetPoint" + p)]
        if d: doll[i] = "Doll" + d[0][1:]
    done = until(lambda: now("A")[PZ] != "ClearCheck" and now("B")[PZ] != "ClearCheck", 5)
    if not done:
        print("   not the right order:", now("A"))
        for n, i in enumerate(perm): take(who[n % 2], doll[i])
check("solved in both games", until(lambda: all(now(c)[PZ] == "End" for c in "AB"), 25), {c: now(c)[PZ] for c in "AB"})
if done:
    alike("... and alike")
    for n, i in enumerate(items):
        if now("A").get("D" + doll[i][4:], "").startswith("ClearInteract"): take(who[n % 2], doll[i])
print("DOLLS", PZ, f"{sum(ROWS)}/{len(ROWS)}", f"{time.time() - T0:.0f} s")
