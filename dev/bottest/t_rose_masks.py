"""t_rose_masks.py (dev test, two linked games in Rose's castle, some mask lying there in both): a mask picked up in one game is in both bags,
gone from both worlds, and both games' mask counters move on. After it the bots' castles have that mask taken.
    python -I t_rose_masks.py [B [A]]      which mask, who picks it up"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
from t_rose_items_bag import bag  # noqa: E402

SPOT = {"A": (-22.4, -10.0, -25.4), "B": (-37.4, -11.6, 4.8), "C": (-13.4, -7.3, -55.1)}
which = sys.argv[1] if len(sys.argv) > 1 else "B"
doer, other = (sys.argv[2], "AB".replace(sys.argv[2], "")) if len(sys.argv) > 2 else ("A", "B")
bad = []


def check(name, ok, got=""):
    print("PASS" if ok else "FAIL", name, "|", str(got)[:300], flush=True)
    if not ok:
        bad.append(name)
    return ok


def look(c, take=None):
    t = lua(c, f"MASK_TAKE = {repr(take) if take else 'nil'} " + snip("_masks.lua"))
    out = {"raw": t}
    for part in t.split(" | "):
        if part.startswith("Mask"):
            k, v = part.split("=", 1)
            out[k] = v
        elif part[:1] in "ABC" and "spawned=" in part:
            out[part[0]] = {w.split("=")[0]: w.split("=")[1] == "true" for w in part.split()[1:]}
    return out


x, y, z = SPOT[which]
lua(doer, f"return B.warp({x + .8}, {y + .1}, {z + .5})"); lua(other, f"return B.warp({x + 2.2}, {y + .1}, {z + 1.2})")
PUT = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('app.Spawn.ItemSpawnInfo')))) do
  if c:call('get_GameObject'):call('get_Name'):find('^SpawnInfo_Mask%sCh10') and not c:get_field('IsSpawned') then return tostring(pcall(c.call, c, 'RequestSpawnOrResume', true)) end
end return 'out already'"""
time.sleep(2)
for c in "AB":                                 # (two of the three wait for their own moment in the story: put out here)
    print(c, "put out:", lua(c, PUT % which), flush=True)
end = time.time() + 12
while time.time() < end and not all(look(c)[which]["body"] for c in "AB"):
    time.sleep(0.5)
time.sleep(1)
was = {c: look(c) for c in "AB"}
had = {c: bag(c) for c in "AB"}
print(doer, was[doer]["raw"]); print(other, was[other]["raw"], flush=True)
if not check("the mask lies there in both", all(was[c][which]["body"] for c in "AB")):
    sys.exit(1)
print("press:", look(doer, which)["raw"], flush=True)
time.sleep(2.5)                                 # (the game shows it up close: Close, as a player does)
lua(doer, snip("vpad.lua")); print("close:", lua(doer, "return tostring(vpress('Cancel', 4))"), flush=True)
t, done = time.time(), {}
while time.time() - t < 12 and len(done) < 6:
    for c in "AB":
        now = look(c)
        new = [i for i, n in bag(c).items() if n > had[c].get(i, 0)]
        for what, ok in (("in the bag", bool(new)), ("gone from the world", not now[which]["body"]), ("counter on", now["MaskCounter"] != was[c]["MaskCounter"])):
            if ok and (c, what) not in done:
                done[(c, what)] = round(time.time() - t, 1)
    time.sleep(0.3)
for c in (doer, other):
    for what in ("in the bag", "gone from the world", "counter on"):
        check(f"{c}: {what}", (c, what) in done, done.get((c, what)))
print("after", look("A")["MaskCounter"], look("B")["MaskCounter"])
print("bad: " + "; ".join(bad) if bad else "== PASS")
sys.exit(1 if bad else 0)
