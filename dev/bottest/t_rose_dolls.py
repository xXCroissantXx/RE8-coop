"""t_rose_dolls.py (dev test, both games just started in Chapter10_2_5 by ch10_pair.py): the doll in the last room (c10_2_Boss 400). The
game has one body of hers and moves it from spawn point to spawn point: she must be at the same one in both games, also back at an old one.
    python -I t_rose_dolls.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402

bad = []
FL = 'local o={} for k,v in pairs(coop8_story_flows()) do o[#o+1]=k.."="..tostring(v) end table.sort(o) return table.concat(o," ")'
DOLLS = ('local o={} for id,e in pairs(coop8_enemies.tracked) do if id:find("EnemySet_02/em1800") and not e.dead and e.go:call("get_DrawSelf") then '
         'local p=e.go:call("get_Transform"):call("get_Position") o[#o+1]=string.format("%s %.2f %.2f %.2f",id,p.x,p.y,p.z) end end return table.concat(o,"|")')


def boss(c):
    return next((int(w.split("=")[1]) for w in lua(c, FL).split() if w.startswith("c10_2_Boss=")), None)


def dolls(c):
    return {w.split()[0]: [float(x) for x in w.split()[1:]] for w in lua(c, DOLLS).split("|") if w}


for c in "AB":
    lua(c, "return B.god_on()")
    if "rec" in sys.argv: lua(c, snip("_rec18.lua"))
for want in () if (boss("A") or 0) >= 400 else (200, 250, 300, 350, 400):
    if want == 350:                             # (the hall's zone moves the story on by itself; 350 waits for a switch)
        for c, d in (("A", 0), ("B", .8)):
            lua(c, f"return B.warp({-284.03 + d}, -17.7, -4.14)")
        time.sleep(4)
    t = time.time()
    while (boss("A") or 0) < want and time.time() - t < 45:
        lua("A", 'sdk.get_managed_singleton("app.LevelFlowManager"):call("sendNextNode","c10_2_Boss") return 1')
        time.sleep(4)
        for c in "AB":
            lua(c, "local e = coop8_event_running(os.clock()) if e then coop8_skip_scene('bot') end return 1")
    print("at", boss("A"), boss("B"), flush=True)
for c, x, z in (("A", -294.0, 5.2), ("B", -293.2, 4.6)):          # (into her room: her story brings her out and moves her on)
    lua(c, f"return B.warp({x}, -17.7, {z})")


def scene(c):
    """a scene runs there: hers in this room are each game's own (played inside, never skipped), and carry her about"""
    return lua(c, "return tostring(coop8_event_running(os.clock()) == true)") == "true"


def over():
    """her part is over (c10_2_Boss 600): both players are in the dark place far away, and her body waits for a later scene there"""
    return max(boss("A") or 0, boss("B") or 0) >= 600


judged = 0


def same(secs, name, was=None):
    """she is at one spawn point, the same in both games (not `was`), and drawn in the same place, for 1.5 s -> that point"""
    end, d, since = time.time() + secs, {}, None
    last = end + 45
    where = None
    while time.time() < end:
        if end < last and any(scene(c) for c in "AB"):        # (one of her scenes hides her for its time: judged after it)
            end = min(last, max(end, time.time() + 8))
        d = {c: dolls(c) for c in "AB"}
        if {c: list(d[c]) for c in "AB"} != where:            # (on her way: the host says a spot once she stands there, and the friend's takes up to
            where = {c: list(d[c]) for c in "AB"}             # 4.5 s more; two moves in a row outlasted the 16 s, 2026-12-29. Apart for good still fails)
            end = min(last, max(end, time.time() + 12))
        i = next(iter(d["A"]), None)
        good = i and i != was and all(list(d[c]) == [i] for c in "AB") and (sum((x - y) ** 2 for x, y in zip(d["A"][i], d["B"][i])) < 1
                                                                            or any(scene(c) for c in "AB"))
        since = (since or time.time()) if good else None
        if good and time.time() - since > 1.5:
            print("PASS", name, "|", d, flush=True)
            global judged
            judged += 1
            return i
        time.sleep(.4)
    if over():
        print("not judged (her part ended meanwhile):", name, flush=True)
        return None
    print("FAIL", name, "|", d, flush=True)
    if lua("A", "return tostring(R18 ~= nil)") == "true":          # (recording: _rec18.lua)
        for c in "AB":
            open(f"results/rec18_dolls_{int(time.time())}_{c}.txt", "w", encoding="utf-8").write("\n".join(lua(c, f'local o = {{}} for i = {k}, math.min(#R18.out, {k + 149}) do o[#o+1] = R18.out[i] end return table.concat(o, "|")').replace("|", "\n") for k in range(1, 1200, 150)))
    bad.append(name)
    return next(iter(d["A"]), None)


S = "c10_2_5_EnemySet_02/em1800_SpawnInfo_"
# (never a spot she stands at: asked there, the game loses her body for good; the storm of 2026-12-28)
MOVE = ('local L = coop8_enemies.live if coop8_alive(L["%s"].info:call("get_spawnInstance")) then return 0 end L["%s"].info:call("requestSuspend", nil) '
        'L["%s"].info:call("requestSpawn", sdk.find_type_definition("app.Spawn.SpawnStateName"):get_field("Spawn"):get_data(nil), nil) return 1')
end, moved = time.time() + 40, set()
while time.time() < end and S + "010" not in moved:                # (her own story moves her from 018 to 010)
    moved |= set(dolls("A")) | set(dolls("B"))
    time.sleep(.5)
print("her story had her at", sorted(i[-3:] for i in moved))
at = same(12, "her own story moves her: the same place in both")
NEXT = {S + "010": S + "018", S + "018": S + "011"}
seen = [at]
HOST = next((c for c in "AB" if lua(c, "return tostring(coop8_enemies_is_host())") == "true"), None)
GUEST = "A" if HOST == "B" else "B"
LEFT = 'local l = coop8_enemies.left and coop8_enemies.left.em1800 or {} local o = {} for k in pairs(l) do o[#o+1] = k end return table.concat(o," ")'
print("host", HOST)
for k in "ABAB":                                                   # (her story may answer with a point of its own choosing)
    time.sleep(2 if "rec" not in sys.argv else __import__("random").uniform(0, 9))
    if over():
        print("her part is over: the rest is not judged")
        break
    to = NEXT.get(at, S + "010")
    back = k == GUEST and to in lua(HOST, LEFT).split()            # (the host's story has been there and moved on: it keeps its own)
    if "rec" in sys.argv: lua(k, f"R18.out[#R18.out+1] = os.date('%H:%M:%S') .. ' == the test moves her to {to[-3:]}' return 1")
    lua(k, MOVE % (to, at or S + "010", to))
    if back:
        time.sleep(3)
        now = same(16, f"the guest's story, behind, has her back at {to[-3:]}: she is where the host's is, in both")
        if now and now == to: print("FAIL she went back to it"); bad.append("back at a left spot")
        at = now
    else:
        at = same(16, f"{k}'s story moves her on from {str(at)[-3:]}: the friend's follows", at)
    seen.append(at)
print("she was at", [i and i[-3:] for i in seen], "back at an old one:", len(set(seen)) < len(seen))
if judged < 3: bad.append(f"only {judged} places judged")
print("== " + ("PASS" if not bad else "FAIL: " + "; ".join(bad)))
