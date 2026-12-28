"""t_dragon_three.py (three games; dragon3.sh starts them): Lady Dimitrescu's last form with a third player. A and B are at the fight (dragon.py watch),
C drops in by loading the host's (B's) world (COOP8_HOST_B=1: B is C's friend 1, as the host
always is over Steam). Then the hits of all three, C's words 1.6 s late in A (over the 1 s another enemy's hit waits): her
health must end the same in all three, no hit lost, none twice. On to her end: dragon_fight.py WHO=ABC after this."""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["COOP8_THREE"] = "1"
from t_boss import *  # noqa: F401,F403
P, ID = "ABC", "c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo"
SN = f"BOSS_ID='{ID}' " + open("snip/_dragon.lua", encoding="utf-8").read()
HOLDER = re.search(r'^HOLDER = """(.*?)"""', open("t_three_hits.py", encoding="utf-8").read(), re.M | re.S).group(1).replace("s = 0.8", "s = 1.6")
before = saves()
at = lambda c: lua(c, "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.1f %.1f %.1f',p.x,p.y,p.z)")
main = lambda c: lua(c, "return tostring((coop8_story_flows() or {}).c02_2_Main)")


def st(c):
    d = dict(re.findall(r"(\w+)=(\S+)", lua(c, SN)))
    d["part"] = lua(c, f"local e=coop8_enemies.tracked['{ID}'] return tostring(e and e.part)")
    return d


hp = lambda: [float(st(c).get("hp", "-1")) for c in P]
if "here" not in sys.argv:
    load_slot.main("C", "3", "fps")
    lua("C", open("bot_prelude.lua", encoding="utf-8").read()); lua("C", QUIET); time.sleep(8)
    print("C sees friends:", lua("C", "local n = 0 for _ in pairs(coop8_friends_here(os.clock())) do n = n + 1 end return tostring(n)"))
    for c, r in zip("ACB", ("guest", "guest", "host")): lua(c, "coop8_join_state.role, coop8_join_state.phase = '%s', nil return 1" % r)
    time.sleep(3); print("roles", [lua(c, "return tostring(coop8_join_role())") for c in P])
    n = info("C")["swaps"]
    check("C asks for the host's world", lua("C", "return tostring(coop8_hostworld_load_now('Bot B'))") == "true")
    check("C is in it", into_play("C", swaps=n + 1))
    lua("C", QUIET); lua("C", "return B.god_on()")
print("places", [at(c) for c in P], "story", [main(c) for c in P])
check("the same story step in all three", len({main(c) for c in P}) == 1, [main(c) for c in P])
if len({main(c) for c in P}) == 1 and st("C").get("part") in (None, "nil"):
    lua("C", "return B.warp(-124.2, 20.9, -40.1)"); time.sleep(6)      # (the stairs, by the others)
s = [st(c) for c in P]
print([{k: x.get(k) for k in ("part", "act", "copy", "hp", "corridorMainFlowNo")} for x in s])
there = check("she is there in all three, run by one", all(x.get("part") not in (None, "nil") for x in s) and [x.get("copy") for x in s].count("false") == 1, [x.get("copy") for x in s])
if not there: sys.exit(done("DRAGON3 (no fight: nothing measured)") or 1)
h = hp(); check("the same health in all three", max(h) - min(h) < 1 and min(h) > 1000, h)
phase = lambda: lua("C", "return tostring(coop8_join_state.role) .. ' ' .. tostring(coop8_join_state.phase)")
r0 = phase(); lua("C", f"return B.hurt('{ID}', 40)"); time.sleep(3); h1 = hp(); r1 = phase()
check("a hit of C's while its join still runs: once in all", max(h1) - min(h1) < 1.5 and h[0] - h1[0] > 5, (r0, r1, h, h1))
print("the join was still on:", r0.startswith("joiner"))
until("C", "return tostring(coop8_join_state.role)", 60, "guest"); time.sleep(3)
print("A holds C's words:", lua("A", HOLDER))
h0 = hp(); lua("C", f"return B.hurt('{ID}', 20)"); time.sleep(3.2); k = lua("A", "return tostring(HOLD.last)"); h1 = hp()
check("a plain hit of C's: once in all", max(h1) - min(h1) < 1.5 and h0[0] - h1[0] > 5, (h0, h1))
one = h0[0] - h1[0]
lua("A", f"HOLD.k = {k} return 1")
for n in range(3):
    h0 = hp(); lua("C", f"return B.hurt('{ID}', 40)"); time.sleep(.5); lua("B", f"return B.hurt('{ID}', 40)"); time.sleep(.3); mid = hp(); time.sleep(4); h1 = hp()
    took = [round(a - b, 1) for a, b in zip(h0, h1)]
    check("C's word 1.6 s late in A, B's before it: both hits once in all", max(h1) - min(h1) < 1.5 and abs(took[0] - 4 * one) < 0.15 * 4 * one + 1, (took, "wanted %.1f" % (4 * one), "meanwhile", mid))
h0 = hp()
for n in range(9): lua(P[n % 3], f"return B.hurt('{ID}', 20)")
time.sleep(5); h1 = hp(); took = [round(a - b, 1) for a, b in zip(h0, h1)]
check("nine quick hits by all: the same in all three", max(h1) - min(h1) < 1.5, (took, "wanted about %.1f" % (9 * one)))
lua("A", "HOLD.k = nil return 1")
for c, d in zip(P, ("RE8-coop-test2", "RE8-coop-test", "RE8-coop-test3")):
    e = [x for x in open(f"C:/{d}/re2_framework_log.txt", errors="replace") if re.search(r"coop8_\w+\] .*rror", x)]
    check(f"no script errors in {c}", not e, e[:2] or "")
check("saves unchanged", saves() == before)
sys.exit(done("DRAGON3"))
