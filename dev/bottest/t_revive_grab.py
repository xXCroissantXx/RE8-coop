"""t_revive_grab.py (dev test, two bots, the barn fight save): getting up after a lycan's kill grab, in third person
(owner 2026-11-30: "It didn't actually bring me up after my friend revived"). Load the barn fight first
(load_slot.py A latest tps, load_slot.py B latest fps: Chapter 2-1, c02_1_BarnMain 280). Bot A (third person) loses its
god mode and stands in the fight; the story is moved on to the attack and the fight's attackers (the barn's
em1240_SpawnInfo_I_* points) are asked out; bot B (god mode) waits away and doesn't fight.
The lycans grab A until a kill grab puts it down (the game over we refuse); B comes next to A; A gets up. Before the
fix the kill's event action (app.EventActionController, owner ch1300g54_00_EventPlayerWork) stayed active and A stood
on clip 0, not moving with the game's Walk input (bot A, 2026-11-30 21:32). PASS: A down within 480 s, up, the action
ended, and A walks (>= 0.5 m in 2.5 s of the game's Walk input, answered here as in bot_walk.lua).

    python -I t_revive_grab.py [shots folder]
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import start_pair as sp  # noqa: E402
BT = HERE
SHOTS = sys.argv[1] if len(sys.argv) > 1 else None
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
STATE = """local R = coop8_revive
local go = B.player()
local mo = go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion'))
local l0 = mo and mo:call('getLayer', 0)
local p = go:call('get_Transform'):call('get_Position')
local dc = B.damage_controller()
return string.format('%s %s %.0f %s %.2f %.2f %.2f %.2f', tostring(R.downed), tostring(dc and dc:call('get_isDead')),
    dc and dc:call('get_health') or -1, tostring(l0 and l0:call('get_MotionID')), l0 and l0:call('get_Speed') or -1, p.x, p.y, p.z)"""
def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()
def st():
    return lua("A", STATE).split()
def shot(name):
    if not SHOTS:
        return
    subprocess.run([sys.executable, "-I", os.path.join(BT, "winshot.py"), "A", os.path.join(SHOTS, name), "0.5"], capture_output=True)
log = os.path.join(sp.COPIES["A"]["dir"], "re2_framework_log.txt")
start = sum(1 for _ in open(log, encoding="utf-8", errors="replace"))
print(lua("A", WALK_HOOK))
print(lua("A", "return B.god_off()"))
print(lua("B", "local r = B.god_on() if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return r .. ' ' .. tostring(B.warp(-10.0, -45.2, 160.0))"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
# the fight's attackers out (the game's own SpawnInfo.requestSpawn, as coop8_enemies does): after a fresh start the
# waves don't come by themselves to a player standing still (2026-11-30 22:37, 300 s with no lycan near)
time.sleep(3)
ATTACKERS = """local td = sdk.find_type_definition('app.Spawn.SpawnStateName')
local st = td:get_field('Spawn'):get_data(nil)
local n = 0
for id, l in pairs(coop8_enemies.live or {}) do
    if id:find('Barn_01/em1240_SpawnInfo_I_') and l.info:call('get_isSpawned') ~= true and l.info:call('get_isCompleted') ~= true then
        if pcall(l.info.call, l.info, 'requestSpawn', st, nil) then n = n + 1 end
    end
end
return 'attackers asked out: ' .. n"""
print(lua("A", ATTACKERS))
t0 = time.time()
down_t = None
up = None
a, b, moved = [], [], 0
asked_t = time.time()
while time.time() - t0 < 480:
    time.sleep(2)
    if time.time() - asked_t > 60:              # more attackers while A is still up (a kill grab isn't every grab)
        asked_t = time.time()
        print(lua("A", ATTACKERS))
    s = st()
    if len(s) == 8 and s[0] == "true":
        down_t = time.time()
        print("DOWN after %.0f s: %s" % (down_t - t0, s))
        break
    if int(time.time() - t0) % 20 < 2:
        print("%.0f s: %s" % (time.time() - t0, s))
if not down_t:
    print("A never went down in 480 s")
else:
    time.sleep(2)
    shot("_grab_down_A.png")
    up = None
    while time.time() - down_t < 30:
        time.sleep(1)
        s = st()
        if len(s) == 8 and s[0] == "false":
            up = time.time()
            print("UP after %.0f s: %s" % (up - down_t, s))
            break
        if time.time() - down_t > 2:
            p = (float(s[5]), float(s[6]), float(s[7])) if len(s) == 8 else None
            if p:
                lua("B", "return tostring(B.warp(%f, %f, %f))" % (p[0] + 1.0, p[1], p[2]))
    if up:
        for i in range(4):
            time.sleep(1.5)
            print("after up +%.1f s: %s" % (1.5 * (i + 1), st()))
        shot("_grab_up_A.png")
        a = st()
        print(lua("A", "_G.TRV_WALK_UNTIL = os.clock() + 2.5 return 'walking 2.5 s'"))
        clips = []
        for _ in range(5):
            time.sleep(0.5)
            clips.append(st()[3] if len(st()) == 8 else "?")
        b = st()
        if len(a) == 8 and len(b) == 8:
            moved = ((float(b[5]) - float(a[5])) ** 2 + (float(b[7]) - float(a[7])) ** 2) ** 0.5
            print("walk test: moved %.2f m, clips %s" % (moved, clips))
result = {"down": down_t is not None, "up": bool(down_t) and up is not None, "walk": None}
if down_t and up and len(a) == 8 and len(b) == 8:
    result["walk"] = moved
print(lua("A", "_G.TRV_WALK_UNTIL = 0 return B.god_on()"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end if BOT_FIGHT then BOT_FIGHT.on = true end return 'B as before'"))
lines = [l.strip()[-170:] for i, l in enumerate(open(log, encoding="utf-8", errors="replace")) if i >= start
         and ("coop8_revive" in l or "wjack" in l or "[error]" in l)]
print("A's revive / jack lines:")
ended = [l for l in lines if "the kill's event action ended" in l]
for l in [l for l in lines if "coop8_revive" in l][-6:]:
    print("  ", l)
rows = [("A went down (the lycans' kill)", result["down"]), ("A got up", result["up"]),
        ("the kill's event action ended", bool(ended)), ("A walks again", (result["walk"] or 0) >= 0.5)]
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TRG %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
