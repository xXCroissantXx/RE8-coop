"""t_mercs_follow.py (dev test, 2026-12-22): a guest who does not come along to The Mercenaries. Both copies in one stage, or at the main menu.
Parts: unready (Ready not picked), without (no expansion here), late (Ready picked while the host plays), back (Back on the character screen, then the host's next stage)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
PARTS = sys.argv[1:] or ["unready", "without", "late", "back"]
MENU = "return tostring(coop8_mercs_menu())"
LOG = r"C:\RE8-coop-test2\re2_framework_log.txt"


def size(): return os.path.getsize(LOG)


def said(frm, *words):
    with open(LOG, "rb") as f:
        f.seek(frm); t = f.read().decode("utf-8", "replace")
    return any(w in t for w in words), [l[60:200] for l in t.splitlines() if "coop8_mercs]" in l or "coop8_lobby]" in l and "session data" not in l][-4:]


QUITS = "local c = coop8_mercs_mgr('MercenariesStageController') c:call('onQuitTitle', true, sdk.find_type_definition('app.MercenariesSavePattern'):get_field('Normal'):get_data(nil)) return 1"


def to_main():
    """both to the main menu, the mode's own way: quit the stage, then its menu's way back"""
    for c in "BA":
        if S(c).flow not in (None, "nil") and lua(c, MENU) != "true" and lua(c, "return tostring(coop8_mercs_here())") == "true":
            lua(c, QUITS)
    for c in "BA":
        if lua(c, "return tostring(coop8_mercs_here())") != "true": continue
        till(c, MENU, lambda r: r == "true", 25); time.sleep(1.5)
        lua(c, "MU('GameFlowManager'):call('ReturnMainMenu') return 1")
    for c in "BA":
        till(c, "return tostring(coop8_mercs_here()) .. tostring(coop8_lobby_menu_settled())", lambda r: r == "falsetrue", 30)
    time.sleep(1.5)


def host_starts():
    lua("B", "return tostring(coop8_mercs_start(nil))")
    answer_boxes("B", lambda: lua("B", MENU) == "true", 40)
    time.sleep(1.5); loads_on("B"); lua("B", ms.TITLE_OFF)
    lua("B", "local g = MU('GameFlowManager') g:call('requestLoad', 0) g:call('StartMercenaries') return ''")


def fresh_menu(ready):
    to_main()
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1"); lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua"))
    time.sleep(1); fakes(); time.sleep(2.5)
    lua("A", f"coop8_lobby_set_ready({'true' if ready else 'false'}) return 1"); time.sleep(.5)


if "unready" in PARTS:
    fresh_menu(False); t = size(); host_starts(); time.sleep(6)
    ok, l = said(t, "weren't ready"); check("a guest who isn't ready is told and stays", ok and lua("A", MENU) != "true", l)
if "without" in PARTS:
    lua("A", "REAL_OWNED = REAL_OWNED or coop8_rose_owned coop8_rose_owned = function() return false end return 1")
    fresh_menu(True); t = size(); host_starts(); time.sleep(6)
    ok, l = said(t, "need the Winters' Expansion"); check("a guest without the expansion is told and stays", ok and lua("A", MENU) != "true", l)
    b = until("B", lambda s: s.flow == 17 and s.play, 30)[0]
    check("the host plays on alone", b.flow == 17, b)
    lua("A", "coop8_rose_owned = REAL_OWNED return 1")
if "late" in PARTS:
    fresh_menu(False); host_starts(); until("B", lambda s: s.flow == 17 and s.play, 30)
    # (the lobby does not act on a test's stand-in session here: the same one, given by the function itself)
    lua("A", """REAL_SESSION = REAL_SESSION or coop8_session local s = coop8_session_fake s.chapter = 'The Mercenaries' coop8_session = function() return s end coop8_session_fake = nil return 1""")
    time.sleep(1.5); t = size()
    lua("A", "coop8_lobby_set_ready(true) return 1")
    WANT = "return tostring(coop8_mercs_menu()) .. ' ' .. tostring(coop8_mercs.go)"
    answer_boxes("A", lambda: lua("A", WANT) == "true nil", 40); p = lua("A", WANT)
    ok, l = said(t, "next stage"); check("Ready while the host plays: to the mode's menu, for their next stage", ok and p == "true nil", (p, l))
    lua("B", QUITS); till("B", MENU, lambda r: r == "true", 25); time.sleep(2); loads_on("A")
    lua("B", "local g = MU('GameFlowManager') g:call('requestLoad', 0) g:call('StartMercenaries') return ''")
    p = till("A", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)", lambda r: r in ("pick", "load"), 30)
    check("and into it with the next one", p in ("pick", "load"), p); time.sleep(2.5); press("A", "GUIRogueCharacterSelect")
    b, a = until("BA", lambda s: s.flow == 17 and s.play, 40); check("in one run", a.run == b.run and a.flow == 17, (b, a))
    lua("A", "coop8_session_fake = coop8_session() coop8_session = REAL_SESSION return 1"); time.sleep(1)
if "back" in PARTS:
    to_main(); t = size()
    check("up to the character screen", start_together(0, pick=False) is True); time.sleep(2.5)
    press("A", "GUIRogueCharacterSelect", BACK); time.sleep(4)
    ok, l = said(t, "next stage"); check("Back: the guest stays, and is told", ok and lua("A", MENU) == "true" and lua("A", "return tostring(coop8_mercs.go)") == "nil", l)
    b = until("B", lambda s: s.flow == 17 and s.play, 30)[0]; time.sleep(4)
    for c in "B": lua(c, LEAVE)
    b = until("B", lambda s: s.flow == 1, 15)[0]; check("the host does not wait for them", b.flow == 1, b)
    lua("B", QUITS)
    till("B", MENU, lambda r: r == "true", 25); time.sleep(2)
    lua("B", "local g = MU('GameFlowManager') g:call('requestLoad', 0) g:call('StartMercenaries') return ''")
    p = till("A", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)", lambda r: r in ("pick", "load"), 30)
    check("the host's next stage: asked again", p in ("pick", "load"), p); time.sleep(2.5)
    press("A", "GUIRogueCharacterSelect")
    b, a = until("BA", lambda s: s.flow == 17 and s.play, 40); check("and in it together", a.run == b.run and a.flow == 17, (b, a))
end("TMF")
