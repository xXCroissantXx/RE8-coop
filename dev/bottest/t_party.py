"""t_party.py (dev test, three games: bash three.sh first; COOP8_FOUR=1 after four.sh): what the host's two settings do in a party of 3 or 4.

vote   "Everyone agrees": every Skip but the last is only a vote, counted the same in every game; the last one skips for all; then one player
       doesn't watch, and one's game that leaves doesn't hold the others up (nobody waits for a player who isn't there).
tough  a hit of any player does 1/2 (3 players) or 2/5 (4) of a normal one, much tougher 1/3 or 1/4; the same health in every game after each.

    COOP8_THREE=1 python -I -X utf8 t_party.py [vote] [tough]"""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); os.chdir(HERE)
os.environ["COOP8_THREE"] = "1"
import v8bots, lycans  # noqa: E402
P = "ABCD" if os.environ.get("COOP8_FOUR") else "ABC"
N, parts, bad = len(P), sys.argv[1:] or ["vote", "tough"], 0


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


def check(what, ok, more=""):
    global bad
    bad += not ok
    print(("PASS " if ok else "FAIL ") + what + (" | " + str(more) if more != "" else ""), flush=True)
    return ok


def until(f, s=8):
    t = time.time()
    while time.time() - t < s:
        if f(): return True
        time.sleep(.25)
    return False


for c in P: lua(c, open("bot_prelude.lua", encoding="utf-8-sig").read(), 30); lua(c, lycans.QUIET + "return B.god_on()")
check("one party", until(lambda: all(lua(c, "return tostring(coop8_join_role())") == "guest" for c in P[1:]), 60))

if "vote" in parts:
    src = open("t_vote.py", encoding="utf-8").read()
    grab = {}
    for name in ("MENU", "OPEN", "CUT", "STATE"):
        exec(re.search(r"^%s = .*?(?=^[A-Z]+ = |^def )" % name, src, re.M | re.S).group(0), grab)
    MENU, OPEN, STATE = grab["MENU"], grab["OPEN"], grab["STATE"]
    SCENE, PLAY = "c21e210_00", open("snip/_playscene.lua", encoding="utf-8").read()
    cut = lambda c: lua(c, grab["CUT"]) == "true"

    def start(who):
        until(lambda: not any(cut(c) for c in P), 15); time.sleep(1.5)
        for c in who: lua(c, f"PS_NAME = '{SCENE}' " + PLAY)
        return check("the scene runs for " + who, until(lambda: all(cut(c) for c in who), 10), [cut(c) for c in P])

    def skip(c):
        for k in range(4):      # (right after a scene has begun the game doesn't open its menu yet; a player presses again)
            said = lua(c, OPEN)
            if until(lambda: "menu=true" in lua(c, STATE), 3): break
            print("   ", c, "menu not open after try", k + 1, said[:80], lua(c, STATE)[:70], flush=True)
        time.sleep(.7)
        return lua(c, MENU + "if not m then return 'no menu' end m:call('onEventSkip') return 'asked'")

    for c in P: lua(c, "coop8_skip_rule = 'all' return 1")
    time.sleep(1.5)
    check("the host's rule in every game", all(lua(c, "return coop8_vote_rule_now()") == "all" for c in P))
    if start(P):
        time.sleep(2)
        for k, c in enumerate(P[:-1], 1):
            r = skip(c); time.sleep(1.5)
            st = {g: lua(g, STATE) for g in P}
            check(f"vote {k} ({c}): the scene goes on for all", r == "asked" and all("cut=true" in s for s in st.values()), r)
            check(f"vote {k}: every game counts {k} of {N}", all(f"({k} of {N})" in s for s in st.values()), [s[-70:] for s in st.values()])
        r = skip(P[-1])
        check("the last vote skips for all", until(lambda: not any(cut(c) for c in P), 6), r)
        check("no menu or pause left", until(lambda: all("menu=false pause=false excl=false mine=false" in lua(c, STATE) for c in P), 8), [lua(c, STATE)[:60] for c in P])
    if start(P[:-1]):      # (the last one doesn't watch: the votes of those who do are enough, once theirs could have begun)
        time.sleep(6)
        for c in P[:-2]:
            skip(c); time.sleep(1)
            check(f"{c}'s vote alone doesn't skip", all(cut(g) for g in P[:-1]))
        skip(P[-2])
        check("without the one who isn't watching", until(lambda: not any(cut(c) for c in P), 6), [lua(c, STATE)[-70:] for c in P])
    for c in P: lua(c, "coop8_skip_rule = 'anyone' return 1")

if "tough" in parts:
    HP = "local e = coop8_enemies.tracked['%s'] return tostring(e and not e.dead and e.dc:call('get_health') or -1)"
    hp = lambda i: [round(float(lua(c, HP % i)), 1) for c in P]
    ALL = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and e.dc then o[#o + 1] = id end end return table.concat(o, ' ')"
    for c in P: lua(c, lycans.snip("lyc_pool.lua"))
    time.sleep(2)
    for c, x, z in (("A", -30.0, 160.0), ("B", -10.0, 160.0), ("C", -20.0, 150.0), ("D", -24.0, 164.0))[:N]: lua(c, "return B.warp(%f, -44.8, %f)" % (x, z))
    time.sleep(3)
    ids = []
    for _ in range(3):
        lua("A", lycans.snip("lyc_out.lua"))
        until(lambda: len(set.intersection(*[set(lua(c, ALL).split()) for c in P])) >= 3, 12)
        ids = [i for i in sorted(set.intersection(*[set(lua(c, ALL).split()) for c in P])) if min(hp(i)) > 500 and max(hp(i)) - min(hp(i)) < 0.6]
        if len(ids) >= 3: break
    if check("lycans in every game", len(ids) >= 3, len(ids)):
        was, took = lua("A", "return tostring(coop8_enemy_strength)"), {}
        for m, i in zip(("normal", "more", "much"), ids):
            lua("A", "coop8_tough_set('%s') return 1" % m); time.sleep(2.5)
            check(f"{m}: said in every game", all(lua(c, "return coop8_tough_now()").split()[0] == m for c in P), [lua(c, "return coop8_tough_now()") for c in P])
            for who in P:
                h0 = hp(i); lua(who, "return B.hurt('%s', 30)" % i); time.sleep(1.6); h1 = hp(i)
                took[m, who] = h0[0] - h1[0]
                check(f"{m}, {who} hits: the same in every game", max(h1) - min(h1) <= 1.0 and min(h1) > 0, h1)
        for m, want in (("more", 1 / (1 + .5 * (N - 1))), ("much", 1 / N)):
            for who in P:
                q = took[m, who] / max(.1, took["normal", who])
                check(f"{m}: {who}'s hits do {want:.2f} of normal", abs(q - want) < 0.05, "%.2f" % q)
        # a quick mix, tougher on: nothing counts twice or gets lost
        i = ids[0]; lua("A", "coop8_tough_set('more') return 1"); time.sleep(2.5)
        for k in range(12): lua(P[k % N], "return B.hurt('%s', 15)" % i)
        time.sleep(3); h = hp(i)
        check("twelve quick hits by all: the same in every game", max(h) - min(h) <= 1.5 and min(h) > 0, h)
        lua("A", "coop8_tough_set('%s') return 1" % was)
D = dict(A="RE8-coop-test2", B="RE8-coop-test", C="RE8-coop-test3", D="RE8-coop-test4")
for c in P:
    e = [x for x in open(f"C:/{D[c]}/re2_framework_log.txt", errors="replace") if re.search(r"coop8_\w+\] .*rror", x)]
    check(f"no script errors in {c}", not e, e[:2] or "")
print("FAILED %d" % bad if bad else "ALL PASS")
sys.exit(1 if bad else 0)
