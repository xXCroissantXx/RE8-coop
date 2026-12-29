"""t_siege_soak.py <folder> <round> [minutes, default 5] (dev; siege_soak.sh gets both games to c02_1_BarnMain 400 first): the first lycan siege as
hard on the games as it can be: every 2 s one lycan dies, in A's game and B's by turns (the other game kills its own on the friend's word), those
that wait are asked out in one game (the other brings them out on the friend's word), B's game stands still for 25 s twice (it catches up all at once),
both shoot. Then the story goes on to the siege's end. The friend's four crashes (v0.5.2 to v0.5.17) came 0.3 to 1.2 s after just such words."""
import os, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import start_pair as sp
from catchup_test import suspend
from hwlib import lua, snip
DIR, RND = sys.argv[1], sys.argv[2]; MIN = float(sys.argv[3]) if len(sys.argv) > 3 else 5
KILL = """local me = B.player():call('get_Transform'):call('get_Position') local best, bd
for id, e in pairs(coop8_enemies.tracked) do local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  if ok and p and p.y > -90 and not e.dead and id:find('em1240', 1, true) then local d = (p.x-me.x)^2+(p.z-me.z)^2 if not bd or d < bd then best, bd = id, d end end end
if not best then return 'none' end return best:match('[^/]*$') .. ' ' .. tostring(pcall(B.hurt, best, 1000000.0))"""
OUT = """local st = sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil) local n, w = 0, 0
for id, l in pairs(coop8_enemies.live or {}) do if id:find('c02_1_Barn', 1, true) and id:find('em1240', 1, true) and not id:find('_EV_', 1, true) and l.info:call('get_isSpawned') ~= true then
  if l.info:call('get_isCompleted') ~= true then w = w + 1 if n < 2 and not coop8_enemies_spawn_busy(l.info:get_field('CurrentStateHash'), 0) and pcall(l.info.call, l.info, 'requestSpawn', st, nil) then n = n + 1 end end end end
return n .. ' of ' .. w"""
STEP = "return tostring((coop8_story_flows() or {}).c02_1_BarnMain)"
def dead():
    now = sp.copy_pids()
    return [c for c in "AB" if now.get(c) != PIDS.get(c)]
def words(c):
    t = open(os.path.join(sp.COPIES[c]["dir"], "re2_framework_log.txt"), encoding="utf-8", errors="replace").read()
    return {"out on word": t.count("brought out here"), "killed on word": t.count("killed here"), "exceptions": t.count("Exception occurred"), "script errors": sum("coop8_" in l and "rror" in l for l in t.splitlines())}
PIDS = dict(sp.copy_pids())
for c in "AB":
    for f in ("bot_prelude.lua",): lua(c, open(os.path.join(sp.HERE, f), encoding="utf-8").read())
    lua(c, snip("bot_walk.lua")); lua(c, snip("bot_fight.lua"))
    lua(c, "B.god_on() BOT_WALK.on = false BOT_WALK.follow2 = false BOT_FIGHT.on = true return 1")
print("step", lua("A", STEP), lua("B", STEP), "pool", lua("A", snip("lyc_pool.lua")), lua("B", snip("lyc_pool.lua")), flush=True)
for c, x in zip("AB", (-26.0, -20.0)): lua(c, "return B.warp(%f, -45.2, 160.0)" % x)
t0, k, kills, asked, froze, gone = time.time(), 0, 0, 0, 0, []
while time.time() - t0 < MIN * 60 and not gone:
    c = "AB"[k % 2]; k += 1; r = lua(c, KILL); kills += r.endswith("true")
    if k % 3 == 0: r2 = lua("AB"[(k // 3) % 2], OUT); asked += int(r2.split()[0]) if r2[:1].isdigit() else 0
    el = time.time() - t0
    if froze < 2 and el > (froze + 1) * MIN * 60 / 3:
        froze += 1; suspend(PIDS["B"], True); s = time.time()
        while time.time() - s < 25: lua("A", KILL); lua("A", OUT); time.sleep(2)
        suspend(PIDS["B"], False); time.sleep(2)
    if k % 15 == 0: print("%4.0f s step %s kills %d asked %d last %s | %s" % (el, lua("A", STEP), kills, asked, r[:60], r2), flush=True)
    time.sleep(1.6); gone = dead()
for want in ("500", "600", "700", "800"):
    if gone: break
    if lua("A", STEP) not in ("none", "nil") and int(float(lua("A", STEP) or 0)) < int(want): lua("A", 'local m = sdk.get_managed_singleton("app.LevelFlowManager") return tostring(pcall(m.call, m, "sendNextNode", "c02_1_BarnMain"))')
    for _ in range(6): time.sleep(2); lua("AB"[_ % 2], KILL)
    gone = dead()
if not gone: time.sleep(40); gone = dead()
for c in "AB": print(c, words(c))
print("round", RND, "kills", kills, "asked", asked, "step at the end", "-" if gone else (lua("A", STEP), lua("B", STEP)))
print("SIEGE", ("GAME GONE " + ",".join(gone)) if gone else "both alive", flush=True); sys.exit(1 if gone else 0)
