"""t_keydoors.py (dev test, two linked games: main_pair.py <chapter> first): a door with a key: one player uses the key at the door, the way a
player does (its own InteractDoor, the key picked on the game's screen); it's open for the other too, who keeps no use of the key.
    python -I t_keydoors.py <slot pattern, ItemUseCheck@..> x y z <key item id> [first=A|B] [on] [keeps]        (keeps: the key stays in the bags)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
PAT, XYZ, KEY, OPT = sys.argv[1], sys.argv[2:5], sys.argv[5], sys.argv[6:]
sys.argv = [sys.argv[0], PAT, *XYZ, "lib", *[o for o in OPT if o == "on"]]
import t_slot as t  # noqa: E402
from t_slot import lua, check, until, keys, slots, ROWS  # noqa: E402
who = next((o[-1] for o in OPT if o.startswith("first=")), "A"); o = "B" if who == "A" else "A"
DOOR = f'''local ST = {{ %s }} local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
for _, p in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.ItemUseCheckParam")))) do
 local g = p:call("get_GameObject") local tr = g:call("get_Transform") local q = tr:call("get_Position")
 if string.format("%s@%.1f,%.1f,%.1f", g:call("get_Name"), q.x, q.y, q.z):find("{PAT}") then
  local root = tr:call("get_Parent"):call("get_Parent") or tr:call("get_Parent")
  local r = tr while r do local n = r:call("get_GameObject"):call("get_Name") if n:find("^sm%d+_") then root = r break end r = r:call("get_Parent") end
  local rg, out = root:call("get_GameObject"), {{}}
  local function kids(x, f) local c = x:call("get_Child") while c do f(c:call("get_GameObject")) kids(c, f) c = c:call("get_Next") end end
  local n = 0
  kids(root, function(k) local d = safe(k.call, k, "getComponent(System.Type)", sdk.typeof("app.InteractDoor"))
   if d then n = n + 1 if ST.press == n then out[#out+1] = "pressed " .. k:call("get_Name") .. " " .. tostring(pcall(d.call, d, "SetForceInteract", B.player())) end end end)
  out[#out+1] = "handles=" .. n
  local bt = rg:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")) out[#out+1] = "tree=" .. tostring(bt and safe(bt.call, bt, "getCurrentNodeName", 0))
  local db = rg:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))
  kids(root, function(k) db = db or safe(k.call, k, "getComponent(System.Type)", sdk.typeof("app.DoorBehavior")) end)
  local lk, an = nil, 0 local function see(d) if d then local l = safe(d.call, d, "IsLocked") if l ~= nil then lk = lk or l end local v = safe(d.get_field, d, "NowAngle") or 0 if math.abs(v) > math.abs(an) then an = v end end end
  see(rg:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))) kids(root, function(k) see(safe(k.call, k, "getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))) end)
  out[#out+1] = "locked=" .. tostring(lk) out[#out+1] = "angle=" .. tostring(an)
  return table.concat(out, " ") end end return "no door"'''
door = lambda c, press="": lua(c, DOOR.replace("%s", press, 1) if press else DOOR.replace("%s", "", 1))
field = lambda c, k: dict(x.split("=", 1) for x in door(c).split() if "=" in x).get(k)
lua(who, f"coop8_bag_jobs.slot_test = function() coop8_bag_jobs.slot_test = nil sdk.get_managed_singleton('app.InventoryManager'):call('createAndAddItem', {KEY}, 1, 0, 0) end return 1")
until(lambda: all(KEY in keys(c) for c in "AB"), 14)
print("before", {c: door(c) for c in "AB"})
check("locked in both games", all(field(c, "locked") == "true" for c in "AB"), {c: door(c) for c in "AB"})
used = False
for n in range(1, int(field(who, "handles") or 0) + 1):
    r = door(who, f"press = {n}")
    if not until(lambda: lua(who, t.GUI) == "true", 5):
        print("  handle", n, r); continue
    time.sleep(.9)
    for _ in range(keys(who).index(KEY)):
        lua(who, "return tostring(vpress('LeftDown', 3))"); time.sleep(.45)
    lua(who, "return tostring(vpress('Decide', 4))"); used = True
    break
check(f"{who} pressed it: their bag opened", used, door(who))
check(f"{o}'s bag stayed shut", lua(o, t.GUI) != "true", "")
check("unlocked in both games", until(lambda: all(field(c, "locked") == "false" for c in "AB"), 12), {c: door(c) for c in "AB"})
if "keeps" not in OPT:
    check("the key is out of both bags", until(lambda: not any(KEY in keys(c) for c in "AB"), 10), {c: keys(c) for c in "AB"})
time.sleep(6)
bag, swung = False, False
for n in range(1, int(field(o, "handles") or 0) + 1):
    door(o, f"press = {n}"); swung = until(lambda: abs(float(field(o, "angle") or 0)) > 5, 3); bag = bag or lua(o, t.GUI) == "true"
    if swung:
        break
check(f"{o} opens it with a plain push", swung and not bag, {c: door(c) for c in "AB"})
print("KEYDOOR", PAT, f"{sum(ROWS)}/{len(ROWS)}")
