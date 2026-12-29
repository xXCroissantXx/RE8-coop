"""t_doll_storm.py <seed> (dev, both games just started in Chapter10_2_5 by ch10_pair.py): the doll with one body (see t_rose_dolls.py) moved forward along
her spots by both games' stories at once, close together, as two real stories can: after each burst she is at one spot, drawn, the same in both."""
import random, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
src = open(dirname(abspath(__file__)) + "/t_rose_dolls.py", encoding="utf-8").read()
exec(compile(src.split('end, moved = time.time() + 40, set()')[0].replace("for c, x, z in ((\"A\", -294.0, 5.2)", "for c, x, z in ((\"A\", -294.0, 5.2)"), "dolls", "exec"))
for c in "AB": print("rec", c, lua(c, snip("_rec18.lua")))
def dump():
    for c in "AB":
        open(f"results/rec18_{sys.argv[1]}_{c}_{int(time.time())}.txt", "w", encoding="utf-8").write(lua(c, 'local o = {} for i = math.max(1, #R18.out - 500), #R18.out do o[#o+1] = R18.out[i] end return table.concat(o, "\\n")').replace("\\n", "\n"))
random.seed(int(sys.argv[1]))
time.sleep(6)
STATE = ('local o = {} for id, l in pairs(coop8_enemies.live) do if id:find("EnemySet_02/em1800") then local s = l.info:call("get_isSpawned") local n = coop8_alive(l.info:get_field("spawnInstance")) '
         'if s or n then o[#o+1] = id:sub(-3) .. (s and " spawned" or "") .. (n and " body" or "") end end end table.sort(o) return table.concat(o, ", ") .. " host " .. tostring(coop8_enemies_is_host())')
GO = ('local L = coop8_enemies.live for id, l in pairs(L) do if id:find("EnemySet_02/em1800") and id ~= "%s" and l.info:call("get_isSpawned") then l.info:call("requestSuspend", nil) end end '
      'local l = L["%s"] if not l then return "no " end if coop8_alive(l.info:call("get_spawnInstance")) then return "there already" end l.info:call("requestSpawn", sdk.find_type_definition("app.Spawn.SpawnStateName"):get_field("Spawn"):get_data(nil), nil) return 1')
SPOTS = ["011", "012", "019", "014", "015", "016"]
HOST = "A" if lua("A", "return tostring(coop8_enemies_is_host())") == "true" else "B"; GUEST = "B" if HOST == "A" else "A"
n = 0
if len(sys.argv) > 2:
    SPOTS = []
    lua(HOST, GO % (S + "011", S + "011")); same(20, "the host's story moves her to 011")
    for k in range(4):
        if over(): break
        for w, gap in (("010", .25), ("018", 0)): lua(GUEST, GO % (S + w, S + w)); time.sleep(gap)
        time.sleep(1.5); r = same(20, f"two wrong moves by the guest's story, {k + 1}"); n += 1
        if bad and bad[-1].startswith("two"):
            dump()
            for c in "AB": print("  ", c, lua(c, STATE), flush=True)
for i, spot in enumerate(SPOTS[:-1]):
    if over(): break
    first = random.choice("AB"); other = "B" if first == "A" else "A"
    gap = random.choice([0, .05, .2, .5, 1.0, 2.0])
    lua(first, GO % (S + spot, S + spot)); time.sleep(gap)
    if random.random() < .7: lua(other, GO % (S + SPOTS[i + 1], S + SPOTS[i + 1]))
    print(f"-- {first} to {spot}, {other} to {SPOTS[i + 1]} {gap} s later", flush=True)
    r = same(20, f"burst {i + 1}"); n += 1
    if bad and bad[-1] == f"burst {i + 1}":
        dump()
        for c in "AB": print("  ", c, lua(c, STATE), "| left", lua(c, 'local l = coop8_enemies.left and coop8_enemies.left.em1800 or {} local o = {} for k in pairs(l) do o[#o+1] = k:sub(-3) end return table.concat(o," ")'), flush=True)
print("judged", judged, "of", n); print("STORM", "PASS" if not bad and judged else "FAIL", bad)
