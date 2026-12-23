"""t_three.py (dev test, three games: bash three.sh first): a party of 3, A the host, B and C guests.

LINK: every game has two friends, each where that player really is, each with a body of their own there.
HELLO: only the host gives the whole state; a guest asked by the other guest answers with its own things alone.
DOOR: a door C opens opens in A's and B's games.
DOWN / items: "idrop" for one friend reaches that one alone.
LEAVE is not here (it ends the party): t_three_leave.py.

    COOP8_THREE=1 python -I t_three.py
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ["COOP8_THREE"] = "1"
import v8bots  # noqa: E402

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


POS = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)"
for _ in range(40):                              # the two guests' join (the host's chapter, its state) over
    if all(lua(c, "return tostring(coop8_join_role())") == "guest" for c in GUESTS):
        break
    time.sleep(1)
WARPS = {"A": (26.0, -34.33, 91.6), "B": (28.0, -34.33, 92.6), "C": (24.5, -34.33, 92.0), "D": (26.5, -34.33, 93.6)}
for c in P:
    lua(c, "B.god_on() if BOT_WALK then BOT_WALK.on = false BOT_WALK.follow2 = false end return B.warp(%f, %f, %f)" % WARPS[c])
time.sleep(4)
pos = {c: tuple(float(x) for x in lua(c, POS).split()) for c in P}
print(pos)
FRIEND = """local s = coop8_friend_pos(os.clock(), %d)
if not s then return 'none' end
local was = coop8_use(%d)
local b = coop8_ghost_body and coop8_ghost_body()
coop8_use(was)
local p = b and b:call('get_Transform'):call('get_Position')
return string.format('%%.2f %%.2f %%.2f ', s.px, s.py, s.pz) .. (p and string.format('%%.2f %%.2f %%.2f', p.x, p.y, p.z) or 'nobody')"""
WHO = {c: dict(enumerate([x for x in P if x != c], 1)) for c in P}
for c, m in WHO.items():
    for k, w in m.items():
        got = lua(c, FRIEND % (k, k)).split()
        want = pos[w]
        ok = len(got) == 6 and all(abs(float(got[i]) - want[i]) < 0.35 for i in range(3)) and all(abs(float(got[3 + i]) - want[i]) < 0.6 for i in (0, 2))
        check(f"LINK {c} sees {w} as friend {k}, with a body there", ok, " ".join(got) + " want " + str(want))
roles = {c: lua(c, "return tostring(coop8_join_role()) .. ' ' .. tostring(coop8_enemies_is_host()) .. ' ' .. tostring(coop8_my_id)") for c in P}
check("ROLES one host", roles["A"].startswith("host true") and all(roles[c].startswith("guest false") for c in GUESTS), roles)
# events: what each game hears from whom
SPY = """T3_HEARD = {}
if not T3_SPY then T3_SPY = true
  coop8_event_handlers[#coop8_event_handlers + 1] = function(t, from) if T3_HEARD then T3_HEARD[#T3_HEARD + 1] = (from or 1) .. ':' .. t end end end
return 'ok'"""


def spy():
    for c in P:
        lua(c, SPY)


def heard(c, pat):
    return lua(c, "local o = {} for _, x in ipairs(T3_HEARD) do if x:find('%s') then o[#o + 1] = x end end return #o .. '|' .. table.concat(o, ';'):sub(1, 300)" % pat)


spy()
for c in P.replace("C", ""):
    lua(c, "if coop8_slot_hello[2] then coop8_slot_hello[2].t = nil end return 1")          # (one in 10 s)
lua("C", "coop8_send_event('modver ' .. coop8_version) coop8_send_event('hello') return 1")
time.sleep(3)
a, b = heard("C", "flowsync"), heard("C", "%d:look ")
check("HELLO the world from the host alone", a.split("|")[0] != "0" and "2:" not in a.split("|")[1], a[:200])
check("HELLO its look from both", "1:look" in b and "2:look" in b, b[:200])
spy()
lua("A", "coop8_send_event(coop8_to(2, 'idrop t3 0 0 0 0 0')) return 1")
time.sleep(1.5)
b, c_ = heard("B", "idrop t3"), heard("C", "idrop t3")
check("ITEMS for one friend alone", b.startswith("0|") and c_.startswith("1|") and (not FOUR or heard("D", "idrop t3").startswith("0|")), b + " / " + c_)
# a door C opens
DOORS = """local o = {}
for id, d in pairs(coop8_world_doors and coop8_world_doors() or {}) do o[#o + 1] = id .. '=' .. tostring(d) end
return table.concat(o, '\\n')"""
spy()
r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "run_tests.py"), "C", "t_door_near"], capture_output=True, text=True, timeout=90).stdout
print("C: " + r[:160])
time.sleep(1)
got = {x: heard(x, "%d:door ") for x in P if x != "C"}
check("DOOR of C's reaches the others", "PASS" in r and all(("3:door" if x == "D" else "2:door") in v for x, v in got.items()), {x: v[:90] for x, v in got.items()})
for c in P:
    log = open(os.path.join(v8bots.COPIES[c], "re2_framework_log.txt"), encoding="utf-8", errors="replace").read()
    errs = [l for l in log.splitlines() if "coop8" in l and ("rror" in l) and "no error" not in l]
    check(f"LOG {c} no script errors", not errs, errs[-1][:200] if errs else "")
print("== " + ("PASS" if not bad else "FAIL: " + "; ".join(bad)))
sys.exit(1 if bad else 0)
