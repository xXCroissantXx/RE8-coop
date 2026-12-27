"""t_three_hits.py (dev test, three games: bash three.sh first; COOP8_FOUR=1 after four.sh): with 3 or 4 players a hit counts once in every game when
the words of two friends come in another order than they were said (owner 2026-12-27 "Fix both"). In A the words of C are held back 0.8 s:
C hits, B has heard it and hits, A hears B first. Then quick hits by all, still held back: the same health in every game.

    COOP8_THREE=1 python -I -X utf8 t_three_hits.py"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ["COOP8_THREE"] = "1"
import v8bots, lycans  # noqa: E402
P = "ABCD" if os.environ.get("COOP8_FOUR") else "ABC"
bad = 0


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


def check(what, ok, more=""):
    global bad
    bad += not ok
    print(("PASS " if ok else "FAIL ") + what + " | " + str(more), flush=True)
    return ok


HP = "local e = coop8_enemies.tracked['%s'] return tostring(e and not e.dead and e.dc:call('get_health') or -1)"
hp = lambda i: [round(float(lua(c, HP % i)), 1) for c in P]
hit = lambda c, i, n: lua(c, "return B.hurt('%s', %d)" % (i, n))
# A's own words are untouched; what friend HOLD.k says of hits comes HOLD.s later (each in its order)
HOLDER = """HOLD = { q = {}, s = 0.8, held = 0 }
if not HOLD_KEEP then
    HOLD_KEEP = coop8_ev_dispatch
    coop8_ev_dispatch = function(text)
        local k, rest = text:match('^@([123]) (.*)$') k = tonumber(k) or 1
        local w = (rest or text):match('^%S+')
        if w == 'ehd' then HOLD.last = k end
        if HOLD.k == k and (w == 'ehn' or w == 'ehd' or w == 'ehp') then HOLD.q[#HOLD.q + 1] = { t = os.clock(), x = text } HOLD.held = HOLD.held + 1 return end
        return HOLD_KEEP(text)
    end
    re.on_frame(function() while HOLD.q[1] and os.clock() - HOLD.q[1].t > HOLD.s do HOLD_KEEP(table.remove(HOLD.q, 1).x) end end)
end return 'ok'"""
for _ in range(60):
    if all(lua(c, "return tostring(coop8_join_role())") == "guest" for c in P[1:]): break
    time.sleep(1)
for c in P: lua(c, lycans.snip("lyc_pool.lua")); lua(c, lycans.QUIET + "return B.god_on()")
time.sleep(2)
for c, x, z in (("A", -30.0, 160.0), ("B", -10.0, 160.0), ("C", -20.0, 150.0), ("D", -24.0, 164.0))[:len(P)]: lua(c, "return B.warp(%f, -44.8, %f)" % (x, z))
time.sleep(3)
ALL = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and e.dc then o[#o + 1] = id end end return table.concat(o, ' ')"
ids = []
for _ in range(3):
    lua("A", lycans.snip("lyc_out.lua"))
    for _ in range(12):
        time.sleep(1)
        lists = [set(lua(c, ALL).split()) for c in P]
        ids = [i for i in sorted(set.intersection(*lists)) if min(hp(i)) > 300 and max(hp(i)) - min(hp(i)) < 0.6]
        if len(ids) >= 3: break
    if len(ids) >= 3: break
if not check("lycans at the same health in all the games", len(ids) >= 2, len(ids)): sys.exit(1)
time.sleep(3)
print(lua("A", HOLDER)); i = ids[0]
hit("C", i, 20); time.sleep(1.5); k = lua("A", "return tostring(HOLD.last)"); a = hp(i)
check("a plain hit by C: the same everywhere", max(a) - min(a) < 1, a)
lua("A", "HOLD.k = %s return 1" % k); print("C is friend", k, "in A's game")
for n in range(3):
    i = ids[n % len(ids)]; h0 = hp(i); hit("C", i, 40); t = time.time()
    while time.time() - t < 0.6 and float(lua("B", HP % i)) > h0[1] - 5: pass
    b = float(lua("B", HP % i)); seen_a = float(lua("A", HP % i)); hit("B", i, 30); time.sleep(2.6); h = hp(i)
    print("  before", h0, "| B when it hits %.1f, A then %.1f" % (b, seen_a))
    check("the case is the one meant (B had C's hit, A hadn't)", b < h0[1] - 5 and seen_a > h0[0] - 1)
    check("C's hit counts once: the same in every game", max(h) - min(h) < 1.5 and min(h) > 0, h)
i = ids[-1]
for n in range(9): hit(P[n % len(P)], i, 12)
time.sleep(3); h = hp(i)
check("nine quick hits by all, C's words late in A: the same in every game", max(h) - min(h) < 1.5 and min(h) > 0, h)
print("held back:", lua("A", "HOLD.k = nil return tostring(HOLD.held)"), "| waiting left:", [lua(c, "return tostring(coop8_enemies.order and #coop8_enemies.order.q)") for c in P])
print("FAILED" if bad else "ALL PASS"); sys.exit(1 if bad else 0)
