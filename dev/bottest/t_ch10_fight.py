"""t_ch10_fight.py (dev test, two games at the main menu or anywhere: starts them itself): a fight in Shadows of Rose.
Both games in the chapter, linked, their friend's body Rose; enemies out in one game come out in the other, are run by one
game and stand in the same place; HIT: the one who hits takes it over; KILL: dead in both; no script errors.
    python -I t_ch10_fight.py Chapter10_3 13 -41 112 [another x y z for B]"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch10_start as cs  # noqa: E402
import v8bots  # noqa: E402
from hwlib import lua, snip  # noqa: E402

bad = []


def check(what, ok, info=""):
    print(("PASS " if ok else "FAIL ") + what + (" | " + str(info) if info != "" else ""), flush=True)
    if not ok:
        bad.append(what)
    return ok


SEE = """local o = {}
for id, e in pairs(coop8_enemies.tracked) do
  local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  local mo = ok and e.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion'))
  local l = mo and mo:call('getLayer', 0)
  if ok and p then o[#o + 1] = string.format('%s %s %.2f %.2f %.2f %s', id, e.dead and 'dead' or l and l:call('get_Jacked') == true and 'held' or coop8_enemies.puppets[id] and 'copy' or 'run', p.x, p.y, p.z, tostring(e.hp)) end
end
return table.concat(o, string.char(10))"""


def see():
    out = {}
    for c in "AB":
        out[c] = {}
        for l in lua(c, SEE).splitlines():
            w = l.split()
            if len(w) == 6:
                out[c][w[0]] = {"st": w[1], "p": tuple(float(x) for x in w[2:5]), "hp": w[5]}
    return out


def both(s):
    return [i for i in s["A"] if i in s["B"]]


def alive(s):
    return [i for i in both(s) if s["A"][i]["st"] != "dead" and s["B"][i]["st"] != "dead"]


def wait(code, want, secs):
    t = time.time()
    while time.time() - t < secs:
        if all(want(lua(c, code)) for c in "AB"):
            return True
        time.sleep(1)
    return False


ch, x, y, z = sys.argv[1], *(float(v) for v in sys.argv[2:5])
to_b = [float(v) for v in sys.argv[5:8]] or [x + 1.5, y, z + 1.5]
mark = {c: os.path.getsize(os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")) for c in "AB"}
for c in "AB":
    if not cs.start(c, ch):
        sys.exit(1)
print({c: lua(c, "return B and B.god_on() or 'no B'") for c in "AB"})
for _ in range(25):
    r = [lua(c, "local e = coop8_event_running(os.clock()) if e then coop8_skip_scene('bot') end return tostring(e)") for c in "AB"]
    if r == ["false", "false"]:
        break
    time.sleep(2)
print("scenes:", r)
check("linked: one host, one guest", wait("return tostring(coop8_join_role())", lambda r: r in ("host", "guest"), 60), [lua(c, "return tostring(coop8_join_role())") for c in "AB"])
for c, p in (("A", (x, y, z)), ("B", to_b)):
    print(c, lua(c, "return B.warp(%f, %f, %f)" % tuple(p))[:60])
time.sleep(4)
print({c: lua(c, "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.1f %.1f %.1f', p.x, p.y, p.z)") for c in "AB"})
LOOK = "local s = coop8_ghost_look_state() return tostring(s.key) .. '/' .. tostring(s.built_as)"
wait(LOOK, lambda r: r == "rose/rose", 20)
lk = [lua(c, LOOK) for c in "AB"]
check("the friend's body is Rose in both", lk == ["rose/rose"] * 2, lk)
if not both(see()):
    print("A", lua("A", "SN_N = 4 SN_R = 40 " + snip("_spawn_near.lua")))
ids = []
for _ in range(25):
    time.sleep(1)
    ids = both(see())
    if len(ids) >= 2:
        break
s = see()
print("A has", len(s["A"]), "B has", len(s["B"]))
if check("enemies out in both games", len(ids) >= 1, len(ids)):
    time.sleep(5)
    n = one = near = 0
    worst = 0.0
    for _ in range(10):
        s = see()
        for i in alive(s):
            st = [s[c][i]["st"] for c in "AB"]
            if st == ["held", "held"]:          # (its hiding clip, an event's: each game's own, in the same place)
                continue
            n += 1
            if st.count("run") == 1:
                one += 1
                d = sum((s["A"][i]["p"][k] - s["B"][i]["p"][k]) ** 2 for k in range(3)) ** 0.5
                worst = max(worst, d)
                near += d < 1.5
        time.sleep(1)
    if not check("RUN one game runs each enemy", n > 0 and one >= 0.9 * n, f"{one} of {n} looks"):
        for c in "AB":
            print(c, lua(c, snip("_e_why.lua")))
    check("RUN in the same place in the other game", one > 0 and near >= 0.85 * one, f"{near} of {one} within 1.5 m, worst {worst:.1f}")
    for hitter, other in (("B", "A"), ("A", "B")):
        s = see()
        pick = [i for i in alive(s) if s[hitter][i]["st"] == "copy"]
        if not pick:
            print("(no enemy that", hitter, "follows: HIT not looked at for it)")
            continue
        i = pick[0]
        time.sleep(7)               # (a hit's claim on an enemy holds for some seconds, also against the other's hits)
        h0 = s[other][i]["hp"]
        print(hitter, "hits", i, lua(hitter, f"return B.hurt('{i}', 30)"))
        t0, got = time.time(), None
        while time.time() - t0 < 5 and got is None:
            s = see()
            if i in both(s) and s[hitter][i]["st"] == "run" and s[other][i]["st"] == "copy":
                got = time.time() - t0
        check(f"HIT {hitter} hits: {hitter} runs it, the other follows", got is not None, got and round(got, 1))
        time.sleep(1.5)
        s = see()
        if i in both(s):
            check(f"HIT the health is the same in both", abs(float(s["A"][i]["hp"]) - float(s["B"][i]["hp"])) <= 3 and s["A"][i]["hp"] != h0, [h0, s["A"][i]["hp"], s["B"][i]["hp"]])
    for k in "BABA":
        live = alive(see())
        if not live:
            break
        i = live[-1]
        print(k, "kills", i, lua(k, f"return B.hurt('{i}', 99999)"))
        DEAD = f"local e = coop8_enemies.tracked['{i}'] return tostring(e == nil or e.dead == true)"
        check(f"KILL {k} kills: dead in both", wait(DEAD, lambda r: r == "true", 8), [lua(c, DEAD) for c in "AB"])
for c in "AB":
    with open(os.path.join(v8bots.COPIES[c], "re2_framework_log.txt"), "rb") as f:
        f.seek(mark[c])
        errs = [l for l in f.read().decode("utf-8", "replace").splitlines() if "coop8" in l and "rror" in l and "no error" not in l]
    check(f"LOG {c} no script errors", not errs, errs[-1][:220] if errs else "")
print("== " + ("PASS" if not bad else "FAIL: " + "; ".join(bad)))
sys.exit(1 if bad else 0)
