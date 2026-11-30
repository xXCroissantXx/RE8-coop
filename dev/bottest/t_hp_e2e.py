"""t_hp_e2e.py (dev test, two bots): the friend's health for the marker (coop8_revive.lua "hp", v0.5, 2026-11-30).

    python -I t_hp_e2e.py      (bots A and B linked, in play)

H1 B's health set to half (its damage controller's setHealth): within WAIT s A's R.friend_hp is 0.5 (+/- 0.02) and
   A's marker reads the same (coop8_marker_health).
H2 B back to full: within WAIT s A has 1.0.
H3 nothing changes for 12 s: A's copy is still fresh (B says it again every 10 s), so the marker keeps the bar.
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

WAIT = 6.0
SET = """
local pm = sdk.get_managed_singleton('app.PropsManager')
local go = pm:get_field('<Player>k__BackingField')
for _, c in ipairs(go:call('get_Components'):get_elements()) do
    local ok, st = pcall(c.call, c, 'get_playerstatus')
    if ok and st then
        local dc = st:call('get_damageController')
        local mx = dc:call('get_maxHealth')
        dc:call('setHealth(System.Single, System.Single)', mx * %s, mx + 0.0)
        return string.format('%%.2f', dc:call('get_health') / mx)
    end
end
return 'no player status'
"""
SEEN = ("local R = coop8_revive return string.format('%.2f %.1f %s', R.friend_hp or -1, os.clock() - (R.friend_hp_t or -100), "
        "tostring(coop8_marker_health and coop8_marker_health(os.clock())))")


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r) if ok else "ERROR " + str(r)


def seen():
    f = lua("A", SEEN).split()
    if len(f) != 3:
        return -1.0, 999.0, "nil"
    return float(f[0]), float(f[1]), f[2]


def wait_hp(want):
    end = time.time() + WAIT
    while time.time() < end:
        time.sleep(0.5)
        hp, age, mk = seen()
        if abs(hp - want) <= 0.02:
            return True, hp, age, mk
    hp, age, mk = seen()
    return abs(hp - want) <= 0.02, hp, age, mk


def main():
    for c in ("A", "B"):
        if lua(c, "return tostring(coop8_revive_our_health ~= nil and coop8_friend_pos ~= nil and coop8_friend_pos() ~= nil)") != "true":
            print("SKIP setup: %s has no health share or isn't linked" % c)
            return 0
    rows = []
    # (the bots' god mode tops health up below 90 percent every frame: held off while B is at half)
    lua("B", "T_GOD_WAS = BOT_GOD_ON BOT_GOD_ON = false return 1")
    try:
        print("B's health -> %s" % lua("B", SET % "0.5"))
        ok, hp, age, mk = wait_hp(0.5)
        ok = ok and mk not in ("nil", "") and abs(float(mk) - 0.5) <= 0.02
        rows.append(ok)
        print(("PASS" if ok else "FAIL") + " H1: A sees B's health %.2f (want 0.50), %.1f s old, marker %s" % (hp, age, mk))
        print("B's health -> %s" % lua("B", SET % "1.0"))
        ok, hp, age, mk = wait_hp(1.0)
        rows.append(ok)
        print(("PASS" if ok else "FAIL") + " H2: A sees B's health %.2f (want 1.00)" % hp)
    finally:
        lua("B", "BOT_GOD_ON = T_GOD_WAS return 1")
    time.sleep(12)
    hp, age, mk = seen()
    ok = abs(hp - 1.0) <= 0.02 and age < 11.0 and mk != "nil"
    rows.append(ok)
    print(("PASS" if ok else "FAIL") + " H3: 12 s later A's copy is %.1f s old (want < 11), marker %s" % (age, mk))
    print("HP %d/%d" % (sum(rows), len(rows)))
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main())
