"""t_mercs_review.py (dev test, 2026-12-22): what the review of The Mercenaries found, each as a player meets it. Bot B hosts, A is its guest.
Parts: keys left loading again twice ended press home apart own.   python -I t_mercs_review.py start <parts> (from the main menu), or in a run already"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
PARTS = [a for a in sys.argv[1:] if a != "start"]
MENU = "return tostring(coop8_mercs_menu())"
GO = "return tostring(coop8_mercs.go and coop8_mercs.go.phase)"
STAGE0 = "local g = coop8_mercs_mgr('GameFlowManager') g:call('requestLoad', 0) g:call('StartMercenaries') return ''"
HOLD = "REAL_PLAY = REAL_PLAY or coop8_in_play coop8_in_play = function() return false end return 1"
FREE = "if REAL_PLAY then coop8_in_play = REAL_PLAY end return 1"


def size(c): return os.path.getsize(LOG[c])


def tail(c, frm):
    with open(LOG[c], "rb") as f:
        f.seek(frm); return f.read().decode("utf-8", "replace")


def shop(new=None, secs=40):
    r = until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != new, secs)
    return r


if "start" in sys.argv: start_together(0)
for c in "AB":
    lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); lua(c, open("bot_prelude.lua", encoding="utf-8").read()); lua(c, FREE); loads_on(c); lua(c, "coop8_revive_off = nil return B.god_on()")
if "keys" in PARTS:
    n = [lua(c, "local n, all = 0, 0 for _, f in ipairs(coop8_resync_providers) do local ok, r = pcall(f) for _, l in ipairs(ok and r or {}) do all = all + 1 if l:sub(1, 5) == 'ikey ' then n = n + 1 end end end return n .. ' of ' .. all") for c in "AB"]
    check("no key item of the mode goes to a friend", all(x.startswith("0 of") for x in n), n)
    t = size("A"); lua("A", "for _, h in ipairs(coop8_event_handlers) do pcall(h, 'ikey = 269218988 1', 1) end return 1"); time.sleep(1)
    check("and none of a friend's is taken here", "not taken" in tail("A", t), tail("A", t)[-150:])
if "left" in PARTS:
    for c in "AB":
        lua(c, "local G, E = coop8_gimmicks, coop8_enemies G.crate_broken.TESTX = true G.crate_pending.TESTX = os.clock() E.pending_kill.TESTX = true E.pending_done.TESTX = os.clock() E.mine.TESTX = true return 1")
    old = S("B").run; menu_call("B", RESTART); r = shop(old); time.sleep(3)
    left = [lua(c, "local G, E = coop8_gimmicks, coop8_enemies return tostring(G.crate_broken.TESTX) .. tostring(G.crate_pending.TESTX) .. tostring(E.pending_kill.TESTX) .. tostring(E.pending_done.TESTX) .. tostring(E.mine.TESTX)") for c in "AB"]
    check("nothing of the last run's world in the next", set(left) == {"nil" * 5} and r[0].run == r[1].run, (left, r))
if "loading" in PARTS:
    old = S("B").run; lua("A", HOLD); menu_call("B", RESTART)
    time.sleep(1); lua("A", FREE); time.sleep(.3)
    till("A", "return tostring(coop8_mercs.run and coop8_mercs.run.id)", lambda x: x != old, 15); lua("A", HOLD)          # (they go along, and look at the loading screen)
    b = until("B", lambda s: s.flow == 17 and s.play and s.run != old, 30)[0]; time.sleep(23); lua("B", LEAVE); time.sleep(3)
    b = S("B"); check("a guest loading for 25 s is waited for", b.flow == 17, b)
    lua("A", FREE); time.sleep(4); a = S("A"); check("and has the first shop", a.flow == 17 and a.floor == 0, a)
    lua("A", LEAVE); r = until("BA", lambda s: s.flow == 1, 20); check("then both go on", all(s.flow == 1 and s.floor == 1 for s in r), r)
if "again" in PARTS:
    if S("B").flow != 17: old = S("B").run; menu_call("B", RESTART); shop(old)
    time.sleep(6.5); fr = S("B").floor; lua("A", LEAVE); lua("B", LEAVE)
    till("B", "return tostring(coop8_mercs_mgr('MercenariesStageController') and coop8_mercs_fld(coop8_mercs_mgr('MercenariesStageController'), '_StageFlow'))", lambda x: x not in ("17", "17.0"), 8, 0.05)
    for _ in range(3): lua("B", LEAVE)
    r = until("BA", lambda s: s.flow in (1, 17) and s.floor > fr and s.play, 20); check("the exit pressed again on the way: no area skipped", all(s.flow == 1 and s.floor == fr + 1 for s in r), r)
if "twice" in PARTS:
    old = S("B").run; lua("A", HOLD); menu_call("B", RESTART)
    b = until("B", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != old, 30)[0]; time.sleep(2); menu_call("B", RESTART)
    b2 = until("B", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != b.run and s.run != old, 30)[0]; lua("A", FREE)
    r = until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run == b2.run, 40)
    check("two restarts before the guest followed: both in the last one", b2.run != b.run and r[0].run == r[1].run, (b, r))
if "ended" in PARTS and fight("ended"):
    lua("A", "B.god_off() coop8_revive_off = true return 1"); time.sleep(.5)
    for _ in range(12):
        if S("A").flow != 1: break
        lua("A", KILL); time.sleep(.8)
    check("the guest's own run ends", to_result("A") is True, S("A")); time.sleep(6)
    lua("B", GOAL); until("B", lambda s: s.flow == 7, 10); lua("B", NEXT)
    b = until("B", lambda s: s.flow == 17 and s.play, 20)[0]; time.sleep(1); lua("B", LEAVE); b = until("B", lambda s: s.flow == 1, 12)[0]
    check("the host isn't held at the next exit by them", b.flow == 1, b)
    lua("A", "coop8_revive_off = nil return B.god_on()"); old = S("B").run; menu_call("B", RESTART); r = shop(old)
    check("the host's restart takes them along again", r[0].run == r[1].run and all(s.flow == 17 for s in r), r)
if "press" in PARTS and fight("press"):
    lua("B", "local t = coop8_mercs_mgr('TimeController') local _, f = MF(t, 'AdjustTimeSec') t:set_field(f, MF(t, 'AdjustTimeSec') - t:call('get_remainTimeSec') + 1.0) return ''")
    until("BA", lambda s: s.flow in (7, 12), 20); to_result(); old = S("A").run; menu_call("A", RESTART); time.sleep(3)
    check("the guest's Restart waits for the host", S("A").flow == 12, S("A")); print("   their screen:", lua("A", CLEAR % "return 'shown'"))
    lua("A", "coop8_session_fake.state = 'none' return 1"); a = until("A", lambda s: s.flow == 17 and s.floor == 0 and s.play, 25)[0]
    check("the host is gone: it is done after all", a.flow == 17, a)
    fakes(); time.sleep(2); menu_call("B", QUIT); menu_call("A", QUIT); boxes_ok("AB", lambda: all(lua(c, MENU) == "true" for c in "AB"), 30)
if "apart" in PARTS:
    # both at the mode's menu: the host starts, the guest goes Back and picks a stage of their own
    lua("B", STAGE0); till("A", GO, lambda x: x == "pick", 30); time.sleep(2.5); press("A", "GUIRogueCharacterSelect", BACK); time.sleep(3)
    lua("A", STAGE0); r = until("BA", lambda s: s.flow == 17 and s.play, 40); check("two runs of one stage", r[0].run != r[1].run, r)
    time.sleep(6); lua("A", LEAVE); lua("B", LEAVE); r = until("BA", lambda s: s.flow == 1, 20); time.sleep(11)
    lua("B", "for _, h in ipairs(coop8_event_handlers) do end coop8_send_event('crate TESTY') return 1"); time.sleep(1.5)
    check("what the host breaks there isn't broken here", lua("A", "return tostring(coop8_gimmicks.crate_pending.TESTY)") == "nil")
    lua("A", "return B.god_off()"); time.sleep(.3)
    for _ in range(8):
        lua("A", KILL); time.sleep(.6)
        d = lua("A", "return tostring(coop8_revive.downed)")
        if d == "true" or S("A").flow != 1: break
    check("a fatal hit there is the end, nobody can come", d == "false" and until("A", lambda s: s.flow != 1, 8)[0].flow != 1, (d, S("A")))
    lua("A", "coop8_revive.allow_death = nil return B.god_on()")
if "own" in PARTS:
    # the guest in a stage of their own, the host starts another
    if lua("A", MENU) == "true": lua("A", STAGE0); until("A", lambda s: s.flow == 17 and s.play, 30)
    if lua("B", MENU) != "true": menu_call("B", QUIT); till("B", MENU, lambda x: x == "true", 25); time.sleep(2)
    print("   from", S("A")); lua("B", STAGE0)
    boxes_ok("A", lambda: lua("A", GO) == "pick", 45); p = lua("A", GO); check("the guest leaves theirs and is asked for a character", p == "pick", (p, S("A")))
    time.sleep(2.5); press("A", "GUIRogueCharacterSelect"); r = until("BA", lambda s: s.flow == 17 and s.play, 40)
    check("and is in the host's run", r[0].run == r[1].run and all(s.flow == 17 for s in r), r)
if "home" in PARTS and fight("home"):
    lua("A", HOLD); menu_call("B", QUIT); till("B", MENU, lambda x: x == "true", 25); time.sleep(1); lua("B", "local g = coop8_mercs_mgr('GameFlowManager') return tostring(pcall(g.call, g, 'ReturnMainMenu'))")
    till("B", "return tostring(coop8_mercs_here())", lambda x: x == "false", 30); time.sleep(1); lua("A", FREE)
    r = till("A", "return tostring(coop8_mercs_here())", lambda x: x == "false", 45); check("a guest who comes later goes back to the main menu too", r == "false", (r, S("A")))
for c in "AB": lua(c, FREE)
end("TMV")
