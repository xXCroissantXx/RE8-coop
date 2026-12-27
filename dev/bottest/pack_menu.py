"""pack_menu.py (dev only): waits till both of the launcher's games answer and stand at the main menu (the title screen pressed as a player does)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ["COOP8_PACK"] = "1"
import start_pair as sp, ch_start
t = time.time()
while time.time() - t < 100 and len(sp.copy_pids()) < 2: time.sleep(1)
for c in "AB":
    ok = sp.wait_gui(c, "GUITitle", 100) or sp.wait_gui(c, "GUIMainMenu", 5)
    for _ in range(5):
        if sp.wait_gui(c, "GUIMainMenu", 1): break
        sp.gui_call(c, "app.GUITitle", "onMainMenu"); time.sleep(4)
    print(c, "main menu", sp.wait_gui(c, "GUIMainMenu", 5), round(time.time() - t), "s", flush=True)
