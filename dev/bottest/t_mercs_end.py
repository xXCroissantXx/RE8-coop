"""t_mercs_end.py (dev test, 2026-12-22): going down, everybody down, time up, the host's Restart and Quit, a guest's own Quit.
Both copies in one run (after t_mercs_areas.py), or: python -I t_mercs_end.py start
Parts (all of them by default): down, goal, alldown, restart, time, late, guestquit, quit"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mercslib import *  # noqa: E402,F401,F403
from t_mercs_end_lib import *  # noqa: E402,F401,F403
PARTS = [a for a in sys.argv[1:] if a != "start"] or ["down", "goal", "alldown", "restart", "time", "late", "guestquit", "quit"]
if "start" in sys.argv:
    start_together(0)
for c in "AB":
    lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); loads_on(c)
if "down" in PARTS and fight("down"):
    lua("A", "B.god_off() coop8_revive.no_revive = true return 1"); time.sleep(0.5)      # (they stand side by side)
    lua("A", KILL); time.sleep(1.5)
    check("a player killed goes down", lua("A", "return tostring(coop8_revive.downed)") == "true")
    c0 = S("A"); time.sleep(3); c1 = S("A")
    check("the run and its clock go on", c1.flow == 1 and 2.0 < c0.left - c1.left < 4.5, (c0, c1))
    lua("A", "coop8_revive.down_t = os.clock() - 200 return 1"); time.sleep(1)
    check("no limit on the ground here: time is the limit", lua("A", "return tostring(coop8_revive.downed)") == "true")
    lua("A", "coop8_revive.no_revive = nil return 1"); lua("B", TO_B)
    up = till("A", "return tostring(coop8_revive.downed)", lambda r: r == "false", 15)
    check("the friend gets them up", up == "false")
    time.sleep(5); d = clocks()
    check("one clock after it", S("A").flow == 1 and abs(d) < 0.35, f"{d:+.2f} s")
if "goal" in PARTS and fight("goal"):
    lua("A", "B.god_off() return 1"); time.sleep(0.5); lua("A", KILL); time.sleep(1.5)
    check("down again", lua("A", "return tostring(coop8_revive.downed)") == "true")
    lua("B", GOAL)
    b, a = until("BA", lambda s: s.flow == 7, 20)
    check("the friend finishes the area: the one down goes along", a.flow == b.flow == 7 and a.floor == b.floor and lua("A", "return tostring(coop8_revive.downed)") == "false", (b, a))
    lua("A", "B.god_on() return 1")
if "alldown" in PARTS and fight("alldown"):
    for c in "AB": lua(c, "B.god_off() return 1")
    lua("A", "coop8_revive.no_revive = true return 1")
    time.sleep(0.5); lua("A", KILL); time.sleep(2)
    check("the host sees their friend down", lua("B", "return tostring(coop8_revive.friend_down)") == "true")
    hit = time.time() + 12
    while time.time() < hit and "dead false downed false" in lua("B", STATE):       # (the first hits may still not count)
        lua("B", KILL); time.sleep(0.7)
    print("   host after the hits", lua("B", STATE))
    b, a = until("BA", lambda s: s.flow != 1, 25)
    over = "return tostring(coop8_mercs_fld(coop8_mercs_mgr('MercenariesStageController'), 'IsGameOver'))"
    check("everybody down: the run is over for both", a.flow not in (1, 17) and b.flow not in (1, 17), (b, a, lua("B", over), lua("A", over)))
    lua("A", "coop8_revive.no_revive = nil return 1"); gods(True); time.sleep(3); print("   screens", S("B"), S("A"))
if "restart" in PARTS:
    if S("B").flow not in (1, 17): to_result()
    before = S("B").run
    menu_call("A", RESTART); time.sleep(3)
    check("a guest's Restart does nothing on its own", S("A").run == S("B").run == before and lua("A", FLOW) == "4", (S("B"), S("A")))
    
    menu_call("B", RESTART)
    b, a = until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != before, 40)
    check("the host's Restart restarts both, as a new run", a.flow == b.flow == 17 and a.floor == b.floor == 0 and a.run == b.run != before, (b, a))
    check("with no points left from before", lua("A", TOTAL) == lua("B", TOTAL) == "0", (lua("B", TOTAL), lua("A", TOTAL)))
    gods(True)
    check("and the next area loads", fight("restart") is True)
if "time" in PARTS and fight("time"):
    time.sleep(2); lua("B", "local t = coop8_mercs_mgr('TimeController') local _, f = MF(t, 'AdjustTimeSec') t:set_field(f, MF(t, 'AdjustTimeSec') - t:call('get_remainTimeSec') + 1.0) return ''")
    b, a = until("BA", lambda s: s.flow not in (1, None), 15)
    check("the host's time is up: the run is over for both", a.flow not in (1, 17) and b.flow not in (1, 17), (b, a))
    time.sleep(4); print("   screens", S("B"), S("A"))
if "late" in PARTS:
    # the run is over and the host restarts from the last screen while the guest still looks at the area's result
    if S("B").flow == 1 or S("B").flow == 17 and fight("late"):
        lua("B", "local t = coop8_mercs_mgr('TimeController') local _, f = MF(t, 'AdjustTimeSec') t:set_field(f, MF(t, 'AdjustTimeSec') - t:call('get_remainTimeSec') + 1.0) return ''")
    until("BA", lambda s: s.flow == 7, 20)
    to_result("B"); a = S("A")
    check("the guest is still at the area's result", a.flow == 7, a)
    lua("A", """LATE = {} if not LATE_H then LATE_H = true sdk.hook(sdk.find_type_definition('app.MercenariesStageController'):get_method('UpdateGameRecord'), function() LATE[#LATE + 1] = 'record' end, function(r) return r end) end return 1""")
    menu_call("B", RESTART)
    b, a = until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play, 40)
    check("their record is counted before they go along", lua("A", "return tostring(LATE[1])") == "record")
    check("the late guest restarts too", a.flow == b.flow == 17 and a.run == b.run, (b, a))
    check("and plays on", fight("late, after") is True)
if "guestquit" in PARTS:
    if S("B").flow not in (1, 17): to_result()
    
    menu_call("B", RESTART)
    until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play, 40); time.sleep(6)
    menu_call("A", QUIT); time.sleep(3)
    check("a guest quits alone", S("B").flow == 17 and lua("B", "return tostring(coop8_mercs_party())") == "false", (S("B"), lua("A", FLOW)))
    lua("B", LEAVE); b = until("B", lambda s: s.flow == 1, 15)[0]
    check("the host goes on without them", b.flow == 1 and b.floor == 1, b)
    # the host starts another stage: the guest at the mode's menu comes along
    till("A", "return tostring(coop8_mercs_menu())", lambda r: r == "true", 20); time.sleep(1)
    menu_call("B", QUIT)
    till("B", "return tostring(coop8_mercs_menu())", lambda r: r == "true", 20); time.sleep(2)
    lua("B", "local g = coop8_mercs_mgr('GameFlowManager') g:call('requestLoad', 0) g:call('StartMercenaries') return ''")
    ph = till("A", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)", lambda r: r == "pick", 30)
    check("the host's next stage: the guest is asked again", ph == "pick", ph)
    time.sleep(2); press("A", "GUIRogueCharacterSelect")
    b, a = until("BA", lambda s: s.flow == 17 and s.play, 40)
    check("and comes along", a.flow == b.flow == 17 and a.run == b.run not in ("own", "nil"), (b, a))
if "quit" in PARTS:
    time.sleep(6)
    menu_call("B", QUIT)
    r = [till(c, "return tostring(coop8_mercs_menu())", lambda r: r == "true", 25) for c in "BA"]
    check("the host quits: both at the mode's menu", r == ["true", "true"], r)
    time.sleep(2)
    lua("B", "local g = coop8_mercs_mgr('GameFlowManager') return tostring(pcall(g.call, g, 'ReturnMainMenu'))")
    r = [till(c, "return tostring(coop8_mercs_here())", lambda r: r == "false", 45) for c in "BA"]
    check("the host goes back to the main menu: both do", r == ["false", "false"], r)
    time.sleep(4)
    check("another run, straight from where that leaves them", start_together(0) is not None and S("A").run == S("B").run, (S("B"), S("A")))
end("TME")
