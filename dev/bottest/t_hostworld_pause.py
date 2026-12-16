"""t_hostworld_pause.py (dev test, two bots in play, linked; real keys to B's window): the guest (A) asks for the host's (B) world while the
host's game is stopped in its pause menu. The world still comes, and the host's menu stays open.
    python -I t_hostworld_pause.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import botkeys, load_slot

OPEN = {"pause menu": 'local n = 0 for _, g in ipairs(B.find_all("app.GUIPauseMenu")) do if g:call("get_GameObject"):call("get_DrawSelf") then n = n + 1 end end return tostring(n > 0)'}
KEYS = {"pause menu": ("esc", "esc")}
before = saves()
load_slot.main("B", "1")
lua("B", "BOT_WALK.follow2 = false coop8_join_state.role = 'host' return 1")
try:
    for what in OPEN:
        load_slot.main("A", "3")
        lua("A", "BOT_WALK.follow2 = false coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
        time.sleep(8)
        lua("B", "if bot.unpause then bot.unpause.on = false end return 1")
        botkeys.send("B", "seq", [KEYS[what][0], "wait:2"])
        if not check(f"the host's {what} is open", lua("B", OPEN[what]) == "true"):
            continue
        s0, t = info("A")["swaps"], time.time()
        print("asked:", lua("A", "return coop8_hostworld_load_now('Bot B')"), flush=True)
        came = until("A", "return tostring(coop8_hostworld.q == nil)", 60, every=0.2)
        secs = time.time() - t
        check(f"{what}: still open when the world has come", came and lua("B", OPEN[what]) == "true", f"{secs:.1f} s")
        ok = into_play("A", swaps=s0 + 1)
        a = info("A")
        check(f"{what}: the guest is in the host's world", ok and a["borrowed"] and a["swaps"] == s0 + 1, a["msg"])
        if lua("B", OPEN[what]) == "true":
            botkeys.send("B", "seq", [KEYS[what][1], "wait:1.5"])
        check(f"{what}: the host plays on", until("B", "return tostring(coop8_in_play() == true)", 15) and lua("B", OPEN[what]) != "true")
finally:
    lua("B", "if bot.unpause then bot.unpause.on = true end return 1")
check("saves unchanged", saves() == before)
sys.exit(done("THWPAUSE"))
