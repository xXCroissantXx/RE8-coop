"""finish_b.py: redo copy B's menu steps when start_pair.py gave up on them, then finish as --resume does."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import start_pair as sp
pids = sp.copy_pids()
c = "B"
for attempt in range(5):
    if "GUIMainMenu" in str(sp.gui_list(c)) or "GUIDialog" in str(sp.gui_list(c)):
        break
    sp.gui_call(c, "app.GUITitle", "onMainMenu")
    if sp.wait_gui(c, "GUIMainMenu", 20):
        break
    sp.log(f"copy B: main menu still not open (try {attempt + 1})")
else:
    sys.exit(1)
for attempt in range(6):
    sp.gui_call(c, "app.GUIMainMenu", "onContinue")
    if sp.wait_gui(c, "GUIDialog", 15):
        break
    sp.log(f"copy B: Continue dialog still not open (try {attempt + 1})")
else:
    sys.exit(1)
sp.log("copy B: dialog open; waiting for the owner to be idle")
if not sp.answer_yes(c, pids[c], time.time() + 3 * 3600):
    sp.log("copy B: couldn't answer"); sys.exit(1)
sys.exit(sp.finish(pids))
