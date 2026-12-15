"""t_forbid_die.py (dev test, two bots, lycans.py's lycans): the friend's kill lands on a copy the game forbids to die
(bosses hold themselves at 1 health until their last phase: IEnemyOrder.registerForbidDie; here one is put on a lycan of
bot B's, asked for by B's player). A kills it in A's game. PASS: B's is dead within 3 s when
it follows A's; when B's own game runs it, it stays held (a boss isn't ended before its last phase).
Any village save (slot 3).

    python -I t_forbid_die.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lycans  # noqa: E402
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


ids = lycans.both(lua) or lycans.up(lua)
if not ids:
    print("SKIP no lycan out in both games")
    sys.exit(3)


def who(c):
    """{id: 'copy' (follows the friend's) or 'run'}"""
    return dict(x.split("=") for x in lua(c, "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead then o[#o + 1] = id .. '=' .. (coop8_enemies.puppets[id] and 'copy' or 'run') end end return table.concat(o, ' ')").split())


ORD = "local function order(e) for _, c in ipairs(e.go:call('get_Components'):get_elements()) do if c:get_type_definition():get_method('get_enemyOrder') then return c:call('get_enemyOrder') end end end "


def case(c, other):
    """an enemy held alive in c's game, killed in the other's: its state in c's game 3 s on"""
    st = ORD + "local e = coop8_enemies.tracked['%s'] if not e then return 'gone' end local o = order(e) return string.format('forbid=%%s hp=%%.0f dead=%%s', tostring(o and o:call('get_hasForbidDieRequest')), e.dc:call('get_health') or -1, tostring(e.dc:call('get_isDead')))" % pick
    lua(c, ORD + "local e = coop8_enemies.tracked['%s'] order(e):call('registerForbidDie', B.player()) return 'asked'" % pick)
    time.sleep(0.4)
    before = lua(c, st)
    if "forbid=true" not in before:
        print("ERROR the request didn't register: this tests nothing (%s)" % before)
        sys.exit(2)
    lua(other, "return B.hurt('%s', 100000)" % pick)
    s = ""
    for _ in range(12):
        time.sleep(0.25)
        s = lua(c, st)
        if "dead=true" in s or s == "gone":
            break
    lua(c, ORD + "local e = coop8_enemies.tracked['%s'] if e then pcall(function() order(e):call('removeForbidDie', B.player()) end) end return 1" % pick)
    print("  %s: before %s | after %s" % (pick.split("SpawnInfo_")[-1], before, s))
    return "dead=true" in s or s == "gone"


rows = []
for want, text in (("copy", "B's copy follows A's: A's kill lands, held or not"), ("run", "B's own, in its fight: A's kill leaves it held")):
    pick = None
    for _ in range(40):
        a, b = who("A"), who("B")
        other = "run" if want == "copy" else "copy"
        pick = next((i for i in b if b[i] == want and a.get(i) == other and "em1240" in i), None)
        if pick:
            break
        if want == "run":       # B's player among them, A's away: B's game runs them
            lua("A", "return B.warp(-10.0, -44.8, 160.0)")
            lua("B", "return B.warp(-30.0, -45.0, 160.0)")
        time.sleep(0.5)
    if not pick:
        print("SKIP no lycan for: " + text)
        sys.exit(3)
    died = case("B", "A")
    rows.append((text, died == (want == "copy")))
for n, ok in rows:
    print(("ok   " if ok else "BAD  ") + n)
print("PASS" if all(ok for _, ok in rows) else "FAIL")
