"""pack_hand.py (dev only): player 2's copy opened by itself, with no launcher: what it says and does; closed again"""
import os, sys, time, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ["COOP8_PACK"] = "1"
import start_pair as sp, v8bots, split_pack, threading
from mercslib import lua
d = v8bots.COPIES["B"]; env = dict(os.environ, SteamAppId="1196590", SteamGameId="1196590")
threading.Thread(target=split_pack.mute, daemon=True).start()
p = subprocess.Popen([os.path.join(d, "re8.exe")], cwd=d, env=env, creationflags=0x8 | 0x200)
print("title", sp.wait_gui("B", "GUITitle", 90)); time.sleep(4)
print(lua("B", "return coop8_session().state .. ' ' .. coop8_session().type .. ' saves ' .. tostring(coop8_split.gate) .. ' mount ' .. tostring(coop8_split.folder)"))
subprocess.run([sys.executable, "-I", "winshot.py", "B", sys.argv[1], "0.6"])
import winplace, ctypes
ctypes.windll.user32.PostMessageW(winplace.window(p.pid), 0x10, 0, 0)
try: print("closed", p.wait(20))
except subprocess.TimeoutExpired: p.kill(); print("killed")
