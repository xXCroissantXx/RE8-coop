"""t_rose_doors.py (dev test, two games; starts the chapter in both unless "here"): every door loaded near the start of a chapter of
Shadows of Rose, opened in A by the game's own open request, seen in B 4 m away: B's door opens too (its state), or neither does
(locked). Two leaves of one name and place are told apart by their order.
    python -I t_rose_doors.py Chapter10_1 [here] [max]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ch10_start as cs  # noqa: E402
from hwlib import lua  # noqa: E402

HEAD = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')
local L = {}
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('app.DoorBehavior'))) or {}) do
  local go = c:call('get_GameObject') local t = go:call('get_Transform') local p = t:call('get_Position') local q = t:call('get_Rotation')
  L[#L+1] = { c = c, go = go, p = p, k = string.format('%s@%.1f,%.1f,%.1f/%.1f', go:call('get_Name'), p.x, p.y, p.z, q.y), on = go:call('get_Update') == true }
end
table.sort(L, function(a, b) return a.k .. tostring(not a.on) < b.k .. tostring(not b.on) end)
"""
LIST = HEAD + """local o = {} for i, d in ipairs(L) do o[i] = string.format('%s %s %s %s %.2f %.2f %.2f', d.k:gsub(' ', '_'), tostring(d.c:get_field('DoorState')),
  tostring(d.c:get_field('NowAngle')), tostring(select(2, pcall(d.c.call, d.c, 'IsLocked'))), d.p.x, d.p.y, d.p.z) end return table.concat(o, string.char(10))"""
WARP = """local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')
local mc = pl:call('getComponent(System.Type)', sdk.typeof('app.MoveController'))
return tostring(pcall(mc.call, mc, 'warp(via.vec3, via.Quaternion)', Vector3f.new(%f, %f, %f), pl:call('get_Transform'):call('get_Rotation')))"""
SIDE = """local d = L[@I] local function find(tr, o) local c = tr:call('get_Child') while c do
  local g = c:call('get_GameObject') local i = g:call('getComponent(System.Type)', sdk.typeof('app.InteractDoor')) if i then o[#o+1] = { i, c:call('get_Position'), g:call('get_Name') } end
  find(c, o) c = c:call('get_Next') end return o end
local o = find(d.go:call('get_Transform'), {}) local r = {} for i, x in ipairs(o) do r[i] = string.format('%s %.2f %.2f %.2f', x[3], x[2].x, x[2].y, x[2].z) end
local n = @N if n > 0 then local sp = sdk.create_instance('app.DoorRequestStateSubParam', true):add_ref() pcall(sp.call, sp, '.ctor')
  local w = pl:call('get_Transform'):call('get_Position') local q = d.go:call('get_Transform'):call('get_Rotation')
  sp:set_field('Front', n == 1) sp:set_field('IsOverrideAngle', true) sp:set_field('OverrideAngle', n == 1 and 80.0 or -80.0)
  local r = sdk.find_type_definition('app.DoorRequestStateChangeNames'):get_field('RequestOpenState'):get_data(nil)
  return tostring(pcall(d.c.call, d.c, 'RequestStateChange', r, sp)) end return table.concat(r, string.char(10))"""


SWUNG = ("887278378", "3232296810", "396010129")            # opening, open, pushed


def side(k, n):
    """the door named k (of twins, the one the game runs: the list puts it first)"""
    return HEAD + SIDE.replace("local d = L[@I]", "local d for _, x in ipairs(L) do if x.k:gsub(' ', '_') == '%s' then d = d or x end end" % k).replace("@N", str(n))


def one(l, k):
    return next((x for x in l if x["k"] == k), None)


def doors(c):
    out = []
    for l in lua(c, LIST).splitlines():
        w = l.split()
        if len(w) == 7:
            out.append({"k": w[0], "st": w[1], "a": float(w[2]) if w[2] not in ("nil", "None") else 0.0, "lock": w[3], "p": tuple(map(float, w[4:]))})
    return out


ch = sys.argv[1]
if "here" not in sys.argv:
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
        cs.start(c, ch)
    time.sleep(8)
FREE = "return tostring(coop8_in_play() and not coop8_event_running(os.clock()) and coop8_play_for(os.clock()) > 6)"
end = time.time() + 150                                  # (a chapter's opening scene holds the player: after it)
while time.time() < end and not all("true" in lua(c, FREE) for c in "AB"):
    time.sleep(2)
time.sleep(3)
bad = 0
a, b = doors("A"), doors("B")
print(ch, "doors", len(a), len(b), "same set:", sorted(d["k"] for d in a) == sorted(d["k"] for d in b), "one name twice:", len(a) - len(set(d["k"] for d in a)), flush=True)
seen = set()
most = int(next((x for x in sys.argv[2:] if x.isdigit()), 14))
while len(seen) < most:
    d = next((x for x in doors("A") if x["k"] not in seen), None)          # (more come out on the way)
    if not d:
        break
    k = d["k"]
    seen.add(k)
    sides = [l.split() for l in lua("A", side(k, 0)).splitlines() if len(l.split()) == 4]
    if not sides:
        print("  -", k, "no interaction"); continue
    sx, sy, sz = map(float, sides[0][1:])
    # A on that side, B 1.2 m behind A
    dx, dz = sx - d["p"][0], sz - d["p"][2]
    n = max(0.01, (dx * dx + dz * dz) ** .5)
    for c, m in (("A", 0.2), ("B", 1.4)):
        lua(c, WARP % (sx + dx / n * m, d["p"][1] + 0.1, sz + dz / n * m))
    time.sleep(3.5)
    a0, b0 = one(doors("A"), k), one(doors("B"), k)
    if not a0 or not b0:
        print("  -", k, "not loaded after the warp", bool(a0), bool(b0)); continue
    r = lua("A", side(k, 1)).strip().splitlines()[-1]
    ma = mb = False                                      # (its angle is only written when a swing ends: the states)
    t = time.time()
    while time.time() - t < 4:
        a1, b1 = one(doors("A"), k), one(doors("B"), k)
        ma, mb = ma or bool(a1 and a1["st"] in SWUNG), mb or bool(b1 and b1["st"] in SWUNG)
        if t + 0.8 < time.time() and not ma and "2" not in r:
            r += " 2:" + lua("A", side(k, 2)).strip().splitlines()[-1]                 # (swings the other way only)
        time.sleep(0.25)
    ok = ma == mb
    bad += not ok
    print("  %s %s locked=%s/%s request=%s opened A %s B %s" % ("PASS" if ok else "FAIL", k, a0["lock"], b0["lock"], r, ma, mb), flush=True)
print("TRD", ch, "== PASS" if not bad else "%d bad" % bad)
