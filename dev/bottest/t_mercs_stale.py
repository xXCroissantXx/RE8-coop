"""t_mercs_stale.py (dev test, 2026-12-22): the guest plays the story when the host starts The Mercenaries, and the host has moved on before
the guest's game is at the main menu. Fresh games at the main menu.   python -I t_mercs_stale.py [other|quit] [s before the host's next stage, 0.5]"""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
MENU, GO = "return tostring(coop8_mercs_menu())", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)"
STAGE = "local g = MU('GameFlowManager') g:call('requestLoad', %d) g:call('StartMercenaries') return ''"
WHAT = sys.argv[1] if len(sys.argv) > 1 else "other"
DELAY = float(sys.argv[2]) if len(sys.argv) > 2 else 0.5
for c in "AB": lua(c, "coop8_session_fake = nil return 1"); lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); lua(c, open("bot_prelude.lua", encoding="utf-8").read())
print(subprocess.run([sys.executable, "-I", "load_slot.py", "A", "3"], capture_output=True, text=True).stdout[-120:].strip())
lua("B", "return tostring(coop8_mercs_start(nil))")
answer_boxes("B", lambda: lua("B", MENU) == "true", 40); time.sleep(1.5); loads_on("A"); loads_on("B"); lua("B", ms.TITLE_OFF)
fakes(); time.sleep(2); lua("A", "coop8_lobby_set_ready(true) return 1"); time.sleep(.5)
check("the guest plays the story", lua("A", "return tostring(coop8_in_play()) .. tostring(coop8_mercs_here())") == "truefalse")
lua("B", STAGE % 0); r = until("B", lambda s: s.flow == 17, 25)[0]; first = r.run
lua("B", QUIT); till("B", MENU, lambda x: x == "true", 20)
at = lua("A", GO); print("   the guest meanwhile:", at, lua("A", MENU))
if WHAT == "other":
    time.sleep(DELAY); lua("B", STAGE % 1); b = until("B", lambda s: s.flow == 17, 25)[0]
    check("the host is in another stage", b.run != first, b)
    answer_boxes("A", lambda: lua("A", GO) == "pick", 60); check("the guest is asked for that one", lua("A", "local g = coop8_mercs.go return g and g.phase .. g.stage .. ' ' .. g.id or 'nil'") == f"pick1 {b.run}", lua("A", GO)); time.sleep(2.5)
    press("A", "GUIRogueCharacterSelect"); a = until("A", lambda s: s.flow == 17 and s.play, 40)[0]; check("and is in it", a.run == b.run, (a, b))
else:
    end_t = time.time() + 30; seen = set()
    while time.time() < end_t: seen.add(lua("A", GO)); time.sleep(.5)
    check("the guest isn't asked for the stage the host left", "pick" not in seen and "load" not in seen, seen)
end("TMO")
