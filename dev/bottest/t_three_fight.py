"""t_three_fight.py (dev test, three games: bash three.sh first): a party of 3 and the village's lycans (slot 3).

RUN: every lycan out in all three games is run by exactly one of them, the one the host said, and stands in the others where
it stands in the runner's. HIT: C hits one another game runs: C's game runs it, the others follow. KILL: B kills one: dead
in all three. LEAVE: C's game is stopped: its lycans go to another within 6 s, its body goes, the party of two goes on.

    COOP8_THREE=1 python -I t_three_fight.py [noleave]
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ["COOP8_THREE"] = "1"
import v8bots  # noqa: E402
import start_pair as sp  # noqa: E402
import lycans  # noqa: E402

FOUR = bool(os.environ.get("COOP8_FOUR"))                  # (four games: bash four.sh, COOP8_FOUR=1)
P, GUESTS = ("ABCD", "BCD") if FOUR else ("ABC", "BC")
bad = []


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


def check(what, ok, info=""):
    print(("PASS " if ok else "FAIL ") + what + (" | " + str(info) if info != "" else ""), flush=True)
    if not ok:
        bad.append(what)
    return ok


SEE = """local o = {}
for id, e in pairs(coop8_enemies.tracked) do
  local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  if ok and p and p.y > -90 then
    local pp = coop8_enemies.puppets[id]
    o[#o + 1] = string.format('%s %s %.2f %.2f %.2f %s %s', id, e.dead and 'dead' or pp and 'copy' or 'run', p.x, p.y, p.z, pp and tostring(pp.from or 1) or '-', tostring(coop8_enemies.runner(id)))
  end
end
return table.concat(o, string.char(10))"""


def see():
    out = {}
    for c in P:
        out[c] = {}
        for l in lua(c, SEE).splitlines():
            w = l.split()
            if len(w) == 7:
                out[c][w[0]] = {"st": w[1], "p": tuple(float(x) for x in w[2:5]), "from": w[5], "runner": w[6]}
    return out


def in_all(s):
    return [i for i in s["A"] if all(i in s[c] for c in GUESTS)]


def runners(s, i):
    return [c for c in P if i in s[c] and s[c][i]["st"] == "run"]


for _ in range(60):
    if all(lua(c, "return tostring(coop8_join_role())") == "guest" for c in GUESTS):
        break
    time.sleep(1)
for c in P:
    print(c, "pool:", lua(c, lycans.snip("lyc_pool.lua"))[:80], lua(c, lycans.QUIET + "return B.god_on()"))
time.sleep(3)
for c, x in (("A", -30.0), ("B", -10.0), ("C", -20.0), ("D", -24.0))[:len(P)]:
    print(c, lua(c, "return B.warp(%f, -44.8, %f)" % (x, 160.0 if c in "AB" else 150.0 if c == "C" else 164.0))[:50])
time.sleep(3)
for turn in range(3):
    print("A", lua("A", lycans.snip("lyc_out.lua"))[:120])
    for _ in range(20):
        time.sleep(1)
        ids = in_all(see())
        if len(ids) >= 3:
            break
    if len(ids) >= 3:
        break
if not check("lycans out in all the games", len(ids) >= 2, len(ids)):
    sys.exit(1)
time.sleep(6)
# RUN: looked at 12 times over 12 s; a handover may be in the middle of one look
one, near, n, worst = 0, 0, 0, 0.0
for c in P:
    lua(c, lycans.snip("_gaps.lua"))
for _ in range(12):
    s = see()
    for i in in_all(s):
        if any(s[c][i]["st"] == "dead" for c in P):
            continue
        n += 1
        r = runners(s, i)
        one += len(r) == 1
        if len(r) == 1:
            p = s[r[0]][i]["p"]
            d = max(sum((s[c][i]["p"][k] - p[k]) ** 2 for k in range(3)) ** 0.5 for c in P if c != r[0])
            worst = max(worst, d)
            near += d < 1.5
    time.sleep(1)
pace = {c: lua(c, "return GP_READ()") for c in P}      # (three games on one PC: too slow, they let each other's lycans go)
print("pace:", pace, flush=True)
print("last look:", {i.split("_")[-1]: [s[c][i]["st"] + s[c][i]["from"] for c in P] for i in in_all(s)})
check("RUN one game runs each lycan", n > 0 and one >= 0.9 * n, f"{one} of {n} looks")
check("RUN it stands in the same place in the others", near >= 0.85 * one, f"{near} of {one} within 1.5 m, worst {worst:.1f} (looked at one after the other: a running lycan has moved on)")
# HIT
# (not one that has a player in its grab: the first hit only frees them, it is handed over after - coop8_enemies.lua, take_for_us; 2026-12-23)
def grabs(i):
    return lua("C", f"local p = coop8_enemies.puppets['{i}'] return tostring(p ~= nil and p.ep_buf ~= nil)") == "true"


for _ in range(20):
    s = see()
    pick = [i for i in in_all(s) if runners(s, i) in (["A"], ["B"], ["D"]) and s["C"][i]["st"] == "copy" and not grabs(i)]
    if pick:
        break
    time.sleep(.5)
if check("a lycan C follows", bool(pick), pick[:1]):
    i = pick[0]
    print("C hits", i, lua("C", f"return B.hurt('{i}', 40)"))
    t0, got = time.time(), None
    while time.time() - t0 < 4:
        s = see()
        if i in in_all(s) and runners(s, i) == ["C"]:
            got = time.time() - t0
            break
    check("HIT it goes for C: C's game runs it, the others follow", got is not None, f"{got and round(got, 2)} s; now {[s[c].get(i, {}).get('st') for c in P]}")
# KILL
s = see()
live = [i for i in in_all(s) if all(s[c][i]["st"] != "dead" for c in P)]
if live:
    i = live[-1]
    print("B kills", i, lua("B", f"return B.hurt('{i}', 99999)"))
    t0, ok = time.time(), False
    DEAD = f"local e = coop8_enemies.tracked['{i}'] return tostring(e == nil or e.dead == true)"
    while time.time() - t0 < 5 and not ok:
        ok = all(lua(c, DEAD) == "true" for c in P)
    check("KILL dead in all of them", ok, f"{time.time() - t0:.1f} s, " + str([lua(c, DEAD) for c in P]))
if "noleave" not in sys.argv:
    s = see()
    mine = [i for i in in_all(s) if runners(s, i) == ["C"]]
    lua("C", "return 1")
    pid = sp.copy_pids().get("C")
    import subprocess
    subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True)
    t0 = time.time()
    time.sleep(8)
    left = P.replace("C", "")
    out = {}
    for c in left:                               # its number there: C among each one's friends, in order
        k = [x for x in P if x != c].index("C") + 1
        out[c] = lua(c, "local n = 0 for id, pp in pairs(coop8_enemies.puppets) do if (pp.from or 1) == %d then n = n + 1 end end return n .. ' ' .. tostring(coop8_friend_pos(os.clock(), %d) ~= nil)" % (k, k))
    check("LEAVE nobody follows the one who left", all(o == "0 false" for o in out.values()), out)
    still = {c: [lua(c, f"return tostring(coop8_friend_pos(os.clock(), {k}) ~= nil)") for k, x in enumerate([x for x in P if x != c], 1) if x != "C"] for c in left}
    check("LEAVE the others still see each other", all(v == "true" for l in still.values() for v in l), still)
    both = {}
    for i in mine:
        both[i] = [lua(c, f"local e, p = coop8_enemies.tracked['{i}'], coop8_enemies.puppets['{i}'] return e == nil and 'gone' or e.dead and 'dead' or p and 'copy' or 'run'") for c in left]
    check("LEAVE its lycans are run by one of the others", all(b.count("run") == 1 or "dead" in b or "gone" in b for b in both.values()), both)
for c in P.replace("C", ""):
    log = open(os.path.join(v8bots.COPIES[c], "re2_framework_log.txt"), encoding="utf-8", errors="replace").read()
    errs = [l for l in log.splitlines() if "coop8" in l and ("rror" in l) and "no error" not in l]
    check(f"LOG {c} no script errors", not errs, errs[-1][:200] if errs else "")
print("== " + ("PASS" if not bad else "FAIL: " + "; ".join(bad)))
sys.exit(1 if bad else 0)
