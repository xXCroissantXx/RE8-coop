"""t_tough.py (dev test, two bots linked, lycans out by lycans.py): both games agree on an enemy's health, hit after hit, and the host's
"Enemy strength" makes our hits smaller in every game.

    python -I -X utf8 t_tough.py [default] [same] [mode] [rank] [me] [any]      (none: all)

same  2026-12-26: a friend's hit was put on with the game's own damage, which took it times the hidden difficulty's rate (1.2 here): put right
      half a second later, but a second hit within that time started from the wrong number, and the two games stayed 10 to 12 apart.
      Hits by A, B, A and five quick ones from both: after 1.5 s the two are within 1.
default  a game nobody set (coop8_menu.json without "enemies"): tougher in both, a hit of either does 2/3 of a normal one (owner 2026-12-26).
mode  the host's setting, 2 players: tougher 2/3 of the damage, much tougher 1/2, whoever hits; the guest's own setting says nothing.
any   whatever is out in both games already (Shadows of Rose, The Mercenaries) instead of lycans
me    a hit on us: a quarter more with much tougher, in both games; as ever with the others.
rank  the guest's hidden difficulty follows the host's.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots, lycans  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


rows, parts = [], [a for a in sys.argv[1:] if a != 'any'] or ["default", "same", "mode", "rank", "me"]


def check(name, ok, more=""):
    rows.append(ok)
    print(("PASS " if ok else "FAIL ") + name + (" (" + more + ")" if more else ""), flush=True)


def hp(i):
    return [float(lua(c, "local e = coop8_enemies.tracked['%s'] return tostring(e and e.dc:call('get_health') or -1)" % i)) for c in "AB"]


def hit(c, i, n):
    lua(c, "return B.hurt('%s', %s)" % (i, n))


MODE = "coop8_tough_set('%s') return coop8_enemy_strength"
host = "A" if lua("A", "return tostring(coop8_enemies_is_host())") == "true" else "B"
guest = "B" if host == "A" else "A"
print("host", host, [lua(c, "return tostring(coop8_tough and coop8_tough_set ~= nil)") for c in "AB"])
was_mode = {c: lua(c, "return tostring(coop8_enemy_strength)") for c in "AB"}
if {"same", "mode", "default"} & set(parts):
    any_ = "any" in sys.argv
    ANY = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and e.dc then o[#o + 1] = id end end return table.concat(o, ' ')"
    ids = [i for i in lua("A", ANY).split() if i in lua("B", ANY).split()] if any_ else lycans.both(lua)
    if not any_ and len(ids) < 3:
        ids = lycans.up(lua, 3)
    fresh = [i for i in ids if min(hp(i)) > (250 if any_ else 500) and abs(hp(i)[0] - hp(i)[1]) < 0.6]      # (one the two games already differ on tells nothing)
    if len(fresh) == 1 and any_ and len(parts) == 1:
        fresh *= 2
    if len(fresh) < 2:
        print("SKIP not enough lycans at full health: load the save again")
        sys.exit(2)
if "default" in parts:
    i, NOW = fresh[-1], "local m, ours = coop8_tough_now() return tostring(m) .. ' ' .. tostring(ours)"
    got = [lua(c, NOW) for c in (host, guest)]
    check("nobody set anything: both play tougher, the host's say", got == ["more true", "more false"], " / ".join(got))
    did = {}
    for m in ("as it came", "normal"):
        if m == "normal":
            lua(host, MODE % m)
            time.sleep(2.5)
        for who in "AB":
            h0 = hp(i)
            hit(who, i, 30)
            time.sleep(1.5)
            h1 = hp(i)
            did[m, who] = h0[0] - h1[0]
            check("%s, %s hits: the same in both" % (m, who), abs(h1[0] - h1[1]) <= 1.0 and h1[0] > 0, "took %.1f and %.1f" % (h0[0] - h1[0], h0[1] - h1[1]))
    for who in "AB":
        q = did["as it came", who] / max(0.1, did["normal", who])
        check("%s's hits do two thirds of normal without a setting" % who, abs(q - 1 / 1.5) < 0.05, "%.2f" % q)
    lua(host, MODE % was_mode[host])
if "same" in parts:
    i = fresh[0]
    lua(host, MODE % "normal")
    for who in "ABA":
        hit(who, i, 40)
        time.sleep(1.5)
        a, b = hp(i)
        check("a hit by %s: the same health in both" % who, abs(a - b) <= 1.0 and a > 0, "%.1f and %.1f" % (a, b))
    for k in range(5):
        hit("AB"[k % 2], i, 20)
    time.sleep(2.0)
    a, b = hp(i)
    check("five quick hits from both", abs(a - b) <= 1.0 and a > 0, "%.1f and %.1f" % (a, b))
if "mode" in parts:
    i = fresh[1]
    lua(guest, MODE % "much")
    took = {}
    for m in ("normal", "more", "much"):
        lua(host, MODE % m)
        time.sleep(2.5)
        for who in "AB":
            h0 = hp(i)
            hit(who, i, 30)
            time.sleep(1.5)
            h1 = hp(i)
            took[m, who] = h0[0] - h1[0]
            check("%s, %s hits: the same in both" % (m, who), abs(h1[0] - h1[1]) <= 1.0 and h1[0] > 0, "took %.1f and %.1f" % (h0[0] - h1[0], h0[1] - h1[1]))
    for m, want in (("more", 1 / 1.5), ("much", 0.5)):
        for who in "AB":
            r = took[m, who] / max(0.1, took["normal", who])
            check("%s: %s's hits do %.2f of normal" % (m, who, want), abs(r - want) < 0.05, "%.2f" % r)
    for c in "AB":
        lua(c, MODE % "normal")
if "rank" in parts:
    M = "app.Ch10RankManager" if "Chapter10" in lua(host, "return tostring(coop8_current_chapter())") else "app.RankManager"
    P = "return tostring(sdk.get_managed_singleton('%s'):call('get_RankPoint'))" % M
    was = lua(host, P)
    for pt in (5200, 3300):
        lua(host, "sdk.get_managed_singleton('%s'):call('SetPoint(System.Int32, System.Boolean)', %d, false) return 1" % (M, pt))
        time.sleep(4)
        got = [lua(c, P) for c in (host, guest)]
        check("the hidden difficulty at %d in both" % pt, abs(int(got[0]) - int(got[1])) <= 60 and abs(int(got[0]) - pt) <= 200, " and ".join(got))
    lua(host, "sdk.get_managed_singleton('%s'):call('SetPoint(System.Int32, System.Boolean)', %s, false) return 1" % (M, was))
if "me" in parts:
    # (the bots' god mode fills health up again under 90 %: with a lycan's bite on top nothing was left to measure, 2026-12-26)
    HURT = """BOT_GOD_ON = false local dc = B.damage_controller() local mx = dc:call('get_maxHealth') dc:call('setHealth(System.Single, System.Single)', mx, mx)
local e = nil for _, x in pairs(coop8_enemies.tracked) do e = e or x.go end
dc:call('addManualDamage(via.GameObject, System.Single)', e or B.player(), 40.0) return 'mx ' .. mx"""
    # the hidden difficulty falls as we are hurt, and a step down makes the next bite smaller: held where it was (2026-12-26: 32, 32, 30)
    M = "app.Ch10RankManager" if "Chapter10" in lua(host, "return tostring(coop8_current_chapter())") else "app.RankManager"
    RP = "return tostring(sdk.get_managed_singleton('%s'):call('get_RankPoint'))" % M
    HOLD = "sdk.get_managed_singleton('%s'):call('SetPoint(System.Int32, System.Boolean)', %s, false) return 1" % (M, lua(host, RP))
    lost, seen = {}, []
    for m in ("normal", "more", "much"):
        lua(host, MODE % m)
        time.sleep(2.5)
        for c in "AB":
            took = []
            for _ in range(3):
                seen.append(lua(c, RP))     # (what it had become)
                for g in "AB":
                    lua(g, HOLD)
                # (the least of three: a real bite in between only adds)
                mx = float(lua(c, HURT).split()[-1])
                time.sleep(0.6)
                took.append(mx - float(lua(c, "return tostring(B.damage_controller():call('get_health'))")))
            lua(c, "BOT_GOD_ON = true return 1")
            lost[m, c] = min([t for t in took if t > 1] or [0.0])
    print("hidden difficulty before each hurt:", " ".join(seen))
    lua(host, MODE % "normal")
    for c in "AB":
        n = lost["normal", c]
        check("%s hurt: normal, tougher, much tougher" % c, n > 5 and abs(lost["more", c] - n) < 0.6 and abs(lost["much", c] / n - 1.25) < 0.03,
              "%.1f %.1f %.1f" % (n, lost["more", c], lost["much", c]))
for c in "AB":
    lua(c, MODE % was_mode[c])
print("TGH %d/%d" % (sum(rows), len(rows)))
sys.exit(0 if all(rows) else 1)
