"""t_mercs_three.py (dev test, three games: bash three_menu.sh first): The Mercenaries by three, A the host, B and C guests.
Parts: start, exit, pause, down, whole, leave.   python -I t_mercs_three.py [parts]"""
import os, sys, time
os.environ["COOP8_THREE"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
PARTS = sys.argv[1:] or ["start", "exit", "pause", "down", "whole", "leave"]
FOUR = bool(os.environ.get("COOP8_FOUR"))              # (four games at the menu: bash four_menu.sh, COOP8_FOUR=1)
CS, HOST, GUESTS = ("ABCD", "A", "BCD") if FOUR else ("ABC", "A", "BC")
LAST, FIRST = CS[-1], CS[:-1]
MENU = "return tostring(coop8_mercs_menu())"
GO = "return tostring(coop8_mercs.go and coop8_mercs.go.phase or coop8_mercs.run and 'in')"
same = lambda r: len({s.run for s in r}) == 1 and len({s.floor for s in r}) == 1
for c in CS:
    lua(c, open("bot_prelude.lua", encoding="utf-8").read()); lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); lua(c, "return B.god_on()")
if "start" in PARTS:
    for c in CS: lua(c, "coop8_session_fake = nil return 1")
    time.sleep(1)
    lua("A", FAKE % ("hosting", "2", "Bot A", "1", "-", "hosting"))
    for c in GUESTS: lua(c, FAKE % ("joined", "2", "Bot A", "2", "-", "joined"))
    time.sleep(2.5)
    for c in GUESTS: lua(c, "coop8_lobby_set_ready(true) return 1")
    lua("A", "return tostring(coop8_mercs_start(nil))")
    answer_boxes("A", lambda: lua("A", MENU) == "true", 40); time.sleep(1.5)
    for c in CS: loads_on(c)
    lua("A", ms.TITLE_OFF); lua("A", "local g = MU('GameFlowManager') g:call('requestLoad', 0) g:call('StartMercenaries') return ''")
    ok = answer_boxes(GUESTS, lambda: all(lua(c, GO) in ("pick", "load") for c in GUESTS), 50)
    check("every guest is taken along", ok, [lua(c, GO) for c in GUESTS]); time.sleep(2.3)
    for c in GUESTS: press(c, "GUIRogueCharacterSelect")
    r = until(CS, lambda s: s.flow == 17 and s.play, 45)
    check("all in one shop, one run", all(s.flow == 17 for s in r) and same(r), r)
if "exit" in PARTS:
    time.sleep(3)
    for c in FIRST: lua(c, LEAVE)
    time.sleep(3); r = [S(c) for c in CS]; check("the ones at the exit wait for the last", all(s.flow == 17 for s in r), r)
    lua(LAST, LEAVE); r = until(CS, lambda s: s.flow == 1, 20); check("the last comes: all in the area", all(s.flow == 1 for s in r) and same(r), r)
if "pause" in PARTS:
    # (review 2026-12-22) the host's Restart from the pause menu in the middle of an area: nobody runs ahead of the others in the first shop
    b4 = S("A").run; lua("A", RESTART); r = until(CS, lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != b4, 30)
    check("a restart from the pause menu: all in the first shop", all(s.flow == 17 and s.floor == 0 for s in r) and same(r), r)
    time.sleep(9); r = [S(c) for c in CS]; check("and all stay there until they are at the exit", all(s.flow == 17 and s.floor == 0 for s in r), r)
    for c in CS: lua(c, LEAVE)
    r = until(CS, lambda s: s.flow == 1, 20); check("then on together, to the first area", all(s.flow == 1 and s.floor == 1 for s in r) and same(r), r)
if "down" in PARTS:
    left = min(S(c).left or 0 for c in CS)
    if left > 171: time.sleep(left - 171)
    for c in GUESTS:
        lua(c, "B.god_off() coop8_revive.no_revive = true return 1"); time.sleep(.3)
        for _ in range(12):
            if lua(c, "return tostring(coop8_revive.downed)") == "true": break
            lua(c, KILL); time.sleep(.7)
    time.sleep(3); r = [S(c) for c in CS]
    d = [lua(c, "return tostring(coop8_revive.downed)") for c in CS]
    check("one standing: the run goes on", d == ["false"] + ["true"] * len(GUESTS) and all(s.flow == 1 for s in r), (d, r))
    for c in GUESTS: lua(c, "coop8_revive.no_revive = nil return 1")
    for c in GUESTS:
        x = lua("A", f"local s = coop8_friend_pos(os.clock(), {GUESTS.index(c) + 1}) if not s then return 'none' end return tostring(B.warp(s.px + 0.7, s.py + 0.1, s.pz))")
        up = till(c, "return tostring(coop8_revive.downed)", lambda r: r == "false", 12); check(f"the host gets {c} up", up == "false", (up, x[:60]))
    for c in CS: lua(c, "return B.god_on()")
if "whole" in PARTS:
    end_t, who, seen = time.time() + 95, 0, 0
    while time.time() < end_t:
        r = until(CS, lambda s: s.flow in (1, 17, 12) and (s.play or s.flow == 12), 20); fl = {s.flow for s in r}
        if fl == {12.0}: break
        if len(fl) > 1:
            time.sleep(2); r = [S(c) for c in CS]
            if not check("together", len({s.flow for s in r}) == 1, r): break
            continue
        if fl == {17.0}:
            time.sleep(1.2)
            for c in CS: lua(c, LEAVE)
            r = until(CS, lambda s: s.flow == 1, 20)
            if not check(f"into area {r[0].floor}", all(s.flow == 1 for s in r) and same(r), r): break
        else:
            time.sleep(3); t = [S(c).left for c in CS]; check("one clock", max(t) - min(t) < 1.0, t)
            c = CS[who % len(CS)]; who += 1; lua(c, GOAL); r = until(CS, lambda s: s.flow in (7, 12), 15)
            if not check(f"{c} finishes it for all", all(s.flow in (7, 12) for s in r), r): break
            time.sleep(1); t = [lua(c, TOTAL) for c in CS]; check("one score", len(set(t)) == 1, t)
            for c in CS:
                if S(c).flow == 7: lua(c, NEXT)
            time.sleep(1.5)
    r = until(CS, lambda s: s.flow == 12, 15); check("the stage's result for all", all(s.flow == 12 for s in r), r)
if "leave" in PARTS:
    if S("A").flow == 12:
        time.sleep(5); b4 = S("A").run; menu_call("A", RESTART); boxes_ok(CS, lambda: all(S(c).flow == 17 and S(c).run != b4 for c in CS), 35)
    r = until(CS, lambda s: s.flow == 17 and s.play, 30); check("the host restarts: all again", all(s.flow == 17 for s in r) and same(r), r)
    time.sleep(3)
    for c in FIRST: lua(c, LEAVE)
    time.sleep(2); lua(LAST, QUIT); r = until(FIRST, lambda s: s.flow == 1, 25)
    check("one quits: the ones at the exit go on", all(s.flow == 1 for s in r) and same(r), r)
    check("and that one is at the mode's menu", till(LAST, MENU, lambda r: r == "true", 20) == "true")
for c in LAST:
    e = lua(c, "return tostring(coop8_mercs.err)"); check("no step error in " + c, e == "nil", e)
end("TM3")
