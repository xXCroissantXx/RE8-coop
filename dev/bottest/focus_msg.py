"""focus_msg.py (dev; games in play and linked): the "lost the focus" / "got it" window messages sent to test copy A's own window only (no real focus is touched)."""
import ctypes, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import start_pair as sp
from hwlib import lua
READ = open("t_focus_pause.py", encoding="utf-8").read().split('READ = """', 1)[1].split('"""', 1)[0]
h = sp.window_of(sp.copy_pids()["A"]); post = ctypes.windll.user32.PostMessageW
def look(tag):
    a = lua("A", READ); time.sleep(1); print("%-10s %s\n        -> %s" % (tag, a, lua("A", READ)), flush=True)
look("as it is")
for tag, on in (("got it", 1), ("lost it", 0)):
    for msg, w in ((0x1C, on), (0x06, on), (0x07 if on else 0x08, 0)): post(h, msg, w, 0)
    time.sleep(1); look(tag); time.sleep(2); look("3 s later")
