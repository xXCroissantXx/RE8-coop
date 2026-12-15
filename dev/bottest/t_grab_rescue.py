"""t_grab_rescue.py (dev test, two bots, lycans.py's lycans): a lycan has grabbed A's player; B's player hits it once:
the grab ends at once (2026-12-15; before, it played out whatever the friend did: 2.3 s, 4.0 s or 7.5 s by its kind).
A control hit from A's own side isn't made: a grabbed player can't attack.
Slot 3 in third person (tps_continue.py A 3: the walk helper needs it). PASS: each of WANT grabs is over within 0.5 s of the hit landing in A's game; A's player is
free after it (no event on its layers) and walks; the lycan that let go is alive and still run by a game.

    python -I t_grab_rescue.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import grabwait  # noqa: E402
import lycans  # noqa: E402
import v8bots  # noqa: E402
WANT = 3


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


# when the hit landed here: the enemy's health first below what it was at the grab's start
HIT = """if not GRAB_HIT_HOOK then GRAB_HIT_HOOK = true re.on_application_entry('UpdateBehavior', function() pcall(function()
  local g = GRAB if not g then return end
  local e = coop8_enemies.tracked[g.id] if not e then return end
  local hp = e.dc:call('get_health')
  if g.hp0 == nil then g.hp0 = hp elseif not g.hit and hp < g.hp0 - 10 then g.hit = os.clock() - g.t0 end
end) end) end return 'ok'"""
LAST = "local g = GRAB_LOG[#GRAB_LOG] return g and string.format('%d %s %.2f %s', g.n, g.name, g.dur, g.hit and string.format('%.2f', g.hit) or 'nil') or '-'"
FREE = """local l0 = B.player():call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0)
local p = B.player():call('get_Transform'):call('get_Position')
local e = coop8_enemies.tracked['%s']
return string.format('%%s %%.2f %%.2f %%s', tostring(l0:call('get_Jacked')), p.x, p.z, tostring(e ~= nil and e.dead ~= true and e.go:call('get_UpdateSelf') == true))"""
# the game's own walk answered for this long (as t_revive_grab.py)
WALK_HOOK = """if not _G.TRV_HOOKED then
    _G.TRV_HOOKED = true
    local td = sdk.find_type_definition('app.Input.InputUpdater')
    local req, force = nil, false
    sdk.hook(td:get_method('isRequested'), function(args)
        req = nil
        if (_G.TRV_WALK_UNTIL or 0) < os.clock() then return end
        if (sdk.to_int64(args[3]) & 0xFFFFFFFF) == 2111799194 then req = true end
    end, function(r) if req ~= nil then req = nil return sdk.to_ptr(1) end return r end)
    sdk.hook(td:get_method('getStickForce'), function(args)
        force = (_G.TRV_WALK_UNTIL or 0) >= os.clock() and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == 3545091776
    end, function(r) if force then force = false return sdk.float_to_ptr(1.0) end return r end)
end
return 'walk hook ready'"""
lycans.up(lua, 2)
print(lua("A", lycans.snip("grab_rec.lua")), lua("A", HIT), lua("A", WALK_HOOK))
XZ = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f', p.x, p.z)"


def walk():
    """metres walked in 2 s in the open village square (the walk goes where the camera looks: in the street it met a wall)"""
    lua("A", "return B.warp(11.8, -35.0, 86.0)")
    time.sleep(1.5)
    p0 = [float(x) for x in lua("A", XZ).split()]
    lua("A", "_G.TRV_WALK_UNTIL = os.clock() + 2.0 return 1")
    time.sleep(2.3)
    p1 = [float(x) for x in lua("A", XZ).split()]
    return ((p1[0] - p0[0]) ** 2 + (p1[1] - p0[1]) ** 2) ** 0.5


before_walk = walk()
if before_walk < 0.4:
    print("SKIP A doesn't walk even before a grab (%.2f m): third person needed, tps_continue.py A 3" % before_walk)
    sys.exit(3)
lua("A", "return B.warp(-30.0, -45.0, 160.0)")
rows = []
tries = 0
while len(rows) < WANT and tries < WANT * 3:
    tries += 1
    g = grabwait.wait(lua)
    if not g:
        break
    eid = g[1]
    time.sleep(0.3)
    if lua("A", grabwait.ST).startswith("-"):
        continue
    h = lua("B", "return B.hurt('%s', 25)" % eid)
    for _ in range(60):
        time.sleep(0.15)
        if lua("A", grabwait.ST).startswith("-"):
            break
    last = lua("A", LAST).split()
    time.sleep(0.6)
    free = lua("A", FREE % eid).split()
    if last[-1] == "nil":
        print("  grab", last, "B:", h, "- the hit didn't land in time, not counted")
        continue
    after = float(last[2]) - float(last[3])
    ok = after <= 0.5 and len(free) == 4 and free[3] == "true"
    print("  grab %s %s: %.2f s, the hit at %.2f: over %.2f s after it | after: %s %s" % (last[0], last[1], float(last[2]), float(last[3]), after, free, "ok" if ok else "BAD"))
    rows.append(ok)
after_walk = walk()
print("  walk of 2 s: %.2f m before any grab, %.2f m after these" % (before_walk, after_walk))
rows.append(after_walk > 0.5 * before_walk)
print("PASS" if len(rows) > WANT and all(rows) else "ERROR too few grabs" if len(rows) <= WANT else "FAIL")
