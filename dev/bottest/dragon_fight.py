"""dragon_fight.py (two bots on the tower: dragon.py watch first): Lady Dimitrescu's last form beaten by both players, part by part. Hits from A, B and both; a
player goes on to the next part's zone when she waits for them."""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_boss import *  # noqa: F401,F403
ID = "c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo"
SN = f"BOSS_ID='{ID}' " + open("snip/_dragon.lua", encoding="utf-8").read()
ZONES = {2: (-139.1, 28.2, -34.4), 4: (-135.4, 28.6, -28.5), 5: (-134.5, 42.0, -31.3)}
THREE = os.environ.get("WHO") == "ABC"      # (a third player hits her as well: dragon3.sh)
HIT = float(os.environ.get("HIT", "150"))


def st(c):
    t = lua(c, SN)
    d = dict(re.findall(r"(\w+)=(\S+)", t)); m = re.search(r"she (.*) me (.*)", t)
    if m: d["she"], d["me"] = m.groups()
    d["part"] = lua(c, f"local e=coop8_enemies.tracked['{ID}'] return tostring(e and e.part)"); d["main"] = lua(c, "return tostring((coop8_story_flows() or {}).c02_2_Main)")
    d["busy"] = lua(c, "return tostring(coop8_event_running(os.clock())==true)")
    return d


before, t0, last, still, shown, k, tries, worst, over, gone, climb, climb_t, gone_t = saves(), time.time(), None, time.time(), 0, 0, 0, 0, False, None, None, time.time(), time.time()
if "enter" in sys.argv: lua("B", "return B.warp(-139.1, 28.2, -34.4)")
while time.time() - t0 < float(os.environ.get("FIGHT_S", "480")) and alive_now():
    v = [st(c) for c in "AB"]
    key = [(x.get("part"), x.get("act"), x.get("copy"), x["main"], x["busy"]) for x in v]
    r = next((x for x in v if x.get("copy") == "false"), v[0])
    move = (r.get("act"), r.get("frame"), r.get("she"), r["busy"])
    if move != last: last, still = move, time.time()
    if key != shown:
        print("%5.0f" % (time.time() - t0), *["%s part %s %s%s hp %s c%s flow%s main %s%s me %s |" % (c, x.get("part"), x.get("act"), " copy" if x.get("copy") == "true" else "", x.get("hp"), x.get("corridorHealth"),
              x.get("corridorMainFlowNo"), x["main"], " SCENE" if x["busy"] == "true" else "", x.get("me")) for c, x in zip("AB", v)], "she", r.get("she"), flush=True); shown = key
    worst = max(worst, time.time() - still)
    on = [(x.get("part"), x.get("corridorMainFlowNo"), x["main"], x["busy"], x.get("hp"), x.get("corridorHealth")) for x in v]
    if on != gone: gone, gone_t = on, time.time()
    if time.time() - gone_t > 90:
        print("      nothing goes on for 90 s"); break
    if v[0]["main"] == v[1]["main"] != "2200": over = True; break
    if (r.get("part"), r.get("act")) != climb: climb, climb_t = (r.get("part"), r.get("act")), time.time()
    if r.get("part") == "4" and time.time() - climb_t > 15:      # (she climbs after the player: they go up the stairs to the top)
        first = "AB"[v[1] is r]; print("      up to the top:", first, lua(first, "return B.warp(%s, %s, %s)" % ZONES[5])[:30], flush=True); climb_t = time.time()
        for c in "AB": winshot.main(["", c, f"results/dragon_up_{c}.png", "0.5"])
    if time.time() - still > 12:
        p = int(r.get("part") if str(r.get("part")).isdigit() else 2); n = {1: 2, 2: 4, 3: 4, 4: 5}.get(p, 5); tries += 1
        print(f"      she waits: {'AB'[tries % 2]} goes to the zone of part {n}", lua("AB"[tries % 2], "return B.warp(%s, %s, %s)" % ZONES[n])[:30], flush=True); still = time.time()
        for c in "AB": winshot.main(["", c, f"results/dragon_w{tries}_{c}.png", "0.5"])
        if tries > 8: break
    if all(x["busy"] == "false" for x in v):
        for c in (("A", "B", "C", "ABC") if THREE else ("A", "B", "AB"))[k % (4 if THREE else 3)]: lua(c, f"return B.hurt('{ID}', {HIT})")
        k += 1
    time.sleep(1.0)
check("she never stood still for long", worst < 16, "%.0f s" % worst)
check("beaten, and the story goes on in both", over, [x["main"] for x in v])
for c in "AB": winshot.main(["", c, f"results/dragon_end_{c}.png", "0.5"])
if THREE:
    c = st("C"); print("C:", c)
    check("the third player's story goes on too", until("C", "return tostring((coop8_story_flows() or {}).c02_2_Main)", 30, v[0]["main"]), (c["main"], v[0]["main"]))
check("both games run", alive_now()); check("saves unchanged", saves() == before)
sys.exit(done("DRAGON"))
