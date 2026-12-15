"""t_check_fix_loaded.py (dev test, two bots, slot 3): the world check fixes loaded objects through the drivers'
own events. Both bots are put beside the crate at 58.1,-34.4,131.2 (live there; their followers off for the test).
In A, with A's events held back for 4 s (the check's own answers excepted), the crate is broken by PropsBreakSet, a
locked door both games have loaded is unlocked and opened (the door driver's apply, which sends nothing), and a
supply both have out (an _ItemSet_ResourceItem placement, not Lei or a treasure) is taken (requestKill). Nothing reaches B by the usual
events; B's check must find the differences, ask A ("wfix"), and A answers with its drivers' lines: within 40 s B's
crate is broken, its door unlocked, its supply gone. After the change both bots step 6+ m from the three objects (the
check waits while a player is within 4 m of an object: Task 6's guard). Skip list: a prop's logic tree ("<id>#L") our player never used
is never in A's answer. Changes the bots' world: load slot 3 again afterwards (load_slot.py B 3, then A).

    python -I reload.py AB check world gimmicks items      (first, if those changed)
    python -I t_check_fix_loaded.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from t_snap_split import lua, linked  # noqa: E402

CRATE = "sm83_015@58.1,-34.4,131.2"
SPOT = {"B": (55.5, -34.4, 128.5), "A": (56.5, -34.4, 127.5)}
ALL = r"""local function all(tn) local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
  local a = s:call("findComponents(System.Type)", sdk.typeof(tn)) return a and a:get_elements() or {} end
local function where(go) local p = go:call("get_Transform"):call("get_Position") return string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) end
"""
# the locked doors and the supplies out, one game's (the test takes one both have)
PICK_LUA = ALL + r"""
local out = {}
for id, d in pairs(coop8_world.doors) do if d.c:call("IsLocked") and d.c:call("IsInnerLockDoor") then out[#out + 1] = "door=" .. id end end
for _, c in ipairs(all("app.Spawn.ItemSpawnInfo")) do
  local go = c:call("get_GameObject") local f = go:call("get_Folder")
  if ((f and f:call("get_Path") or "") .. "/"):find("_ItemSet_ResourceItem") and c:call("get_isSpawned") and not c:call("get_isCompleted")
     and not coop8_items_each_own(c:call("get_spawnItemId")) then
    out[#out + 1] = "supply=" .. where(go) end
end
return table.concat(out, " ")
"""

STATE_LUA = ALL + r"""
local crate = "none"
for _, c in ipairs(all("app.PropsBreakItemBoxParam")) do
  local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
  if go:call("get_UpdateSelf") and string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == "CRATE" then
    local pc = go:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
    local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    local node = bt and bt:call("getCurrentNodeName", 0)
    local rec = pc and pc:call("GetSaveSection")
    crate = tostring(node) .. "/" .. tostring(rec and rec:get_field("Broken"))
  end
end
local d = coop8_world.doors["DOOR"]
local door = d and (tostring(d.c:call("IsLocked")) .. "/" .. tostring(d.c:get_field("DoorState"))) or "none"
local shells = "none"
for _, c in ipairs(all("app.Spawn.ItemSpawnInfo")) do
  if where(c:call("get_GameObject")) == "SHELLS" then shells = tostring(c:call("get_isCompleted")) end
end
return crate .. " " .. door .. " " .. shells
"""

# A: hold back A's own events for 4 s (the check's answers go out), then change the three objects the game's way
CHANGE_LUA = ALL + r"""
local orig = coop8_send_event
TCF_HOLD = { orig = orig, t = os.clock(), held = 0 }
local H = TCF_HOLD
coop8_send_event = function(text, quiet)
  if text:sub(1, 1) == "w" or (coop8_check and coop8_check.answering) then return orig(text, quiet) end
  H.held = H.held + 1
end
re.on_frame(function()
  if TCF_HOLD ~= H or H.done then return end
  if os.clock() - H.t > 4 then coop8_send_event = H.orig H.done = true end
end)
local out = {}
for _, c in ipairs(all("app.PropsBreakItemBoxParam")) do
  local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
  if go:call("get_UpdateSelf") and string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == "CRATE" then
    local pc = go:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
    local order = pc:call("get_order")
    out[#out + 1] = "crate " .. tostring(pcall(order.call, order, "PropsBreakSet", true, true, false, false))
  end
end
for _, h in ipairs(coop8_event_handlers) do pcall(h, "door DOOR 3232296810 1 90.0 90.0 0") end
out[#out + 1] = "door sent"
for _, c in ipairs(all("app.Spawn.ItemSpawnInfo")) do
  if where(c:call("get_GameObject")) == "SHELLS" then out[#out + 1] = "supply " .. tostring(pcall(c.call, c, "requestKill", nil)) end
end
return table.concat(out, ", ")
"""

# A: every saved prop tree whose logic ("#L") our player never used: its answer has no "#L" line
SKIP_LUA = r"""
if not coop8_gimmicks_event_for then return "noexport" end
local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local list = s:call("findComponents(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave")):get_elements()
local twins, bad = 0, 0
for _, c in ipairs(list) do
  local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
  local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), p.x, p.y, p.z)
  if coop8_gimmicks.twin[id] and not coop8_gimmicks.lsent[id .. "#L"] then
    twins = twins + 1
    local a, b = coop8_gimmicks_event_for(c)
    if tostring(a):find("#L") or tostring(b):find("#L") then bad = bad + 1 end
  end
end
return twins .. " " .. bad
"""


def place(w):
    return tuple(float(v) for v in w.rsplit("@", 1)[1].split(","))


def clear_spot(ids):
    """a spot near the bots' one, 6+ m (flat) from every object, stepping away from the crate"""
    cx, _, cz = place(CRATE)
    bx, by, bz = SPOT["B"]
    ux, uz = bx - cx, bz - cz
    n = (ux * ux + uz * uz) ** 0.5
    ux, uz = ux / n, uz / n
    cands = [(bx + ux * k, by, bz + uz * k) for k in (4, 6, 8)]
    cands += [(cx + dx, by, cz + dz) for dx, dz in ((8, 0), (-8, 0), (0, 8), (0, -8))]
    for p in cands:
        if all((p[0] - q[0]) ** 2 + (p[2] - q[2]) ** 2 >= 36 for q in map(place, ids)):
            return p
    return None


def state(c, door, supply):
    r = lua(c, STATE_LUA.replace("CRATE", CRATE).replace("DOOR", door).replace("SHELLS", supply)).split()
    return r if len(r) == 3 else None


def picks(c):
    out = {"door": set(), "supply": set()}
    for x in lua(c, PICK_LUA).split():
        k, _, v = x.partition("=")
        if k in out:
            out[k].add(v)
    return out


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    for c in "BA":
        print(c, lua(c, "if BOT_WALK then BOT_WALK.follow2 = false end return tostring(B.warp(%f, %f, %f))" % SPOT[c]))
    try:
        return run()
    finally:
        for c in "AB":
            lua(c, "if BOT_WALK then BOT_WALK.follow2 = true end return 1")


def run():
    time.sleep(12)                                  # the area around the crate loads
    pa, pb = picks("A"), picks("B")
    doors, supplies = sorted(pa["door"] & pb["door"]), sorted(pa["supply"] & pb["supply"])
    if not doors or not supplies:
        print("SKIP no locked door / supply both games have (%d / %d): load slot 3 again" % (len(doors), len(supplies)))
        return 2
    def dist(w):                                    # a supply's item is out only near a player: the nearest
        x, y, z = (float(v) for v in w.rsplit("@", 1)[1].split(","))
        ax, ay, az = SPOT["A"]
        return (x - ax) ** 2 + (y - ay) ** 2 + (z - az) ** 2
    door, supply = doors[0], min(supplies, key=dist)
    print("door", door, "| supply", supply)
    for c in "AB":
        s = state(c, door, supply)
        if not s or s[0] in ("none", "Broken/true") or not s[1].startswith("true/") or s[2] != "false":
            print("SKIP %s: crate, door, supply = %s (want a whole crate, the door locked, the supply out): load slot 3" % (c, s))
            return 2
    print("A changed:", lua("A", CHANGE_LUA.replace("CRATE", CRATE).replace("DOOR", door).replace("SHELLS", supply)))
    away = clear_spot([CRATE, door, supply])
    if away is None:
        print("SKIP no spot 6 m from the crate, door and supply near the crate")
        return 2
    for c, dx in (("B", 0.0), ("A", 1.0)):
        lua(c, "return tostring(B.warp(%f, %f, %f))" % (away[0] + dx, away[1], away[2]))
    t0, ok, s = time.time(), None, None
    while time.time() - t0 < 40:
        time.sleep(1)
        s = state("B", door, supply)
        crate_ok = s and (s[0].startswith("Broken") or s[0].endswith("/true"))
        door_ok = s and s[1].startswith("false/")
        if s and crate_ok and door_ok and s[2] == "true":
            ok = time.time() - t0
            break
    held = lua("A", "return tostring(TCF_HOLD and TCF_HOLD.held)")
    sk = lua("A", SKIP_LUA).split()
    bad = []
    if ok is None:
        bad.append("B after 40 s: crate %s, door locked/state %s, supply taken %s" % tuple(s or ("?", "?", "?")))
    if len(sk) != 2 or sk[1] != "0":
        bad.append("skip list: twins/with #L in the answer = %s" % " ".join(sk))
    if bad:
        print("TCF FAIL " + "; ".join(bad) + " (A held back %s events)" % held)
        return 1
    print("TCF PASS crate door supply in %.0f s, %s untouched prop logics left out (A held back %s events)"
          % (ok, sk[0], held))
    return 0


if __name__ == "__main__":
    sys.exit(main())
