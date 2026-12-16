"""t_hostworld_play.py (dev test, two bots in play, linked): the guest (A) loads the host's (B) world from the co-op menu.
A comes from its own save slot 3. Checks: it lands where the host's world is, keeps its own Lei, the world check finds
nothing (or little) to fix, saving is off there (a reset of the scripts too), a Restart gives the host's world again, an
own save ends it.
    python -I t_hostworld_play.py [tps] [host=<slot, 1>]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import load_slot

TPS = "tps" in sys.argv[1:]
HOST = next((a[5:] for a in sys.argv[1:] if a.startswith("host=")), "1")
before = saves()
for c, slot in (("B", HOST), ("A", "3")):            # each at home, no following (the 4WD's story event is near)
    load_slot.main(c, slot, ("tps" if TPS else "fps") if c == "A" else None)
    lua(c, "BOT_WALK.follow2 = false return 1")
time.sleep(25)
lua("B", "coop8_join_state.role = 'host' return 1")
lua("A", "BOT_WALK.follow2 = false coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
lua("A", INV + "INV(sdk.get_managed_singleton('app.InventoryManager')):call('setMoney', 4321) return 1")
a0, b0 = info("A"), info("B")
print("A", a0); print("B", b0)
print("can ask:", lua("A", "return coop8_hostworld_can_ask()"))
t = time.time()
print("asked:", lua("A", "return coop8_hostworld_load_now('Bot B')"))
while time.time() - t < 60 and info("A").get("waiting"):
    time.sleep(0.2)
print(f"the world came in {time.time() - t:.1f} s:", lua("A", "return (fs.read('coopnet_world_state.txt') or ''):gsub('%s+', ' ')"))
ok = into_play("A", swaps=a0["swaps"] + 1)
a1, b1 = info("A"), info("B")
print(f"in play after {time.time() - t:.0f} s:", a1)
check("in the host's world", ok and a1["borrowed"] and a1["swaps"] == a0["swaps"] + 1, a1["msg"])
d = ((a1["x"] - b1["x"]) ** 2 + (a1["z"] - b1["z"]) ** 2) ** .5
check("at the host's place", d < 6, f"{d:.1f} m")
check("its own Lei kept", a1["money"] == 4321, a1["money"])
check("the same view", a1["tps"] == a0["tps"], a1["tps"])
check("the host's chapter", a1["chapter"] == b1["chapter"], a1["chapter"])
check("joined again", until("A", "return tostring(coop8_join_role())", 90, "guest"), info("A"))
time.sleep(30)
print("world check:", lua("A", "local s = coop8_check_status(os.clock()) return 'differs ' .. tostring(s.differs) .. ', fixed ' .. tostring(s.fixed)"))
# a reset of the scripts (REFramework's "Reset scripts"): still the host's world, still not saved
lua("A", "coop8_hostworld = nil return 1")
import reload
reload.main(["", "A", "hostworld"])
time.sleep(2)
check("still in the host's world after a reset", info("A")["borrowed"])
check("  a new copy of it comes", until("A", "return tostring(coop8_hostworld.text ~= nil)", 40))
# the typewriter opens there, and closes again (nothing is ever confirmed)
lua("A", snip("sv_cancel.lua"))
tw = lua("A", """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local l = sc:call('findComponents(System.Type)', sdk.typeof('app.InteractManualSave')):get_elements()
if not l[1] then return 'none' end
return tostring(pcall(l[1].call, l[1], 'OnSuccessInteract', sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')))""")
if tw != "none":
    time.sleep(3)
    check("the typewriter opens", lua("A", "return tostring(sdk.get_managed_singleton('app.SaveLoadFlowManager'):call('get_isExecute'))") == "true", tw)
    lua("A", "CANCEL_GO = os.clock() + 2 return 1")
    check("  and closes", until("A", "return tostring(sdk.get_managed_singleton('app.SaveLoadFlowManager'):call('get_isExecute'))", 8, "false"))
    time.sleep(1)
else:
    print("no typewriter loaded here")
# saving
n = info("A")["blocked"]
print(lua("A", "local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return pcall(m.call, m, 'requestAutoSave')"))
time.sleep(3)
check("an autosave isn't written", info("A")["blocked"] == n + 1, info("A")["blocked"] - n)
check("  the save files are as they were", saves() == before)
check("the save flow isn't stuck", lua("A", "return tostring(sdk.find_type_definition('app.SaveLoadHelper'):get_method('IsNowSaveLoad'):call(nil))") == "false")
# down, then a real death and the game over screen's Restart: the newest copy of the host's world
s, text_t = info("A")["swaps"], info("A")["text_t"]
lua("A", INV + "RT_GOD, RT_OFF, BOT_GOD_ON, coop8_revive_off = BOT_GOD_ON, coop8_revive_off, false, false "
    "INV(sdk.get_managed_singleton('app.InventoryManager')):call('setMoney', 5432) return 1")
time.sleep(2)
lua("A", "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
check("goes down, not dead", info("A")["down"], "")
check("a newer copy comes while down", until("A", "return tostring(coop8_hostworld.text_t > %r)" % text_t, 30))
lua("A", "coop8_send_event('gameover') coop8_revive.downed = false coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() "
    "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
check("the game over screen", until("A", "return tostring(B.game_over())", 40))
time.sleep(3)
print("Restart:", lua("A", "return B.retry()"))
ok = into_play("A", swaps=s + 1)
a2 = info("A")
check("a Restart: the host's world again", ok and a2["borrowed"] and a2["swaps"] == s + 1, a2)
check("  with the things it had when it went down", a2["money"] == 5432, a2["money"])
check("  alive", lua("A", "return tostring(coop8_revive.downed)") == "false")
lua("A", "BOT_GOD_ON, coop8_revive_off = RT_GOD, RT_OFF return 1")
# the host gone: told, our own copies of the world from then on, and a Restart gives the newest
lua("A", "HW_FP = coop8_friend_pos coop8_friend_pos = function() end coop8_hostworld.fresh_t = os.clock() - 1000 return 1")
s, text_t = info("A")["swaps"], info("A")["text_t"]
check("alone: a copy of our own", until("A", "return tostring(coop8_hostworld.text_t > %r)" % text_t, 30))
check("alone: told", until("A", "return tostring(coop8_hostworld.alone == true)", 20), info("A")["msg"])
lua("A", "coop8_hostworld.fresh_t = os.clock() RT_GOD, RT_OFF, BOT_GOD_ON, coop8_revive_off = BOT_GOD_ON, coop8_revive_off, false, false "
         "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
check("alone: the game over screen", until("A", "return tostring(B.game_over())", 40))
time.sleep(3)
lua("A", "return B.retry()")
ok = into_play("A", swaps=s + 1)
a4 = info("A")
check("alone, a Restart: the host's world as we left it", ok and a4["borrowed"] and a4["swaps"] == s + 1, a4)
lua("A", "coop8_friend_pos = HW_FP BOT_GOD_ON, coop8_revive_off = RT_GOD, RT_OFF return 1")
# an own save
load_slot.main("A", "3")
lua("A", "BOT_WALK.follow2 = false return 1")
a3 = info("A")
check("an own save: out of the host's world", a3["play"] and not a3["borrowed"] and a3["swaps"] == a4["swaps"], a3)
check("  our own Lei, not what we had there", until("A", INV + "return tostring(INV(sdk.get_managed_singleton('app.InventoryManager')):call('getMoney') == 4321)", 20), info("A")["money"])
check("saves unchanged", saves() == before)
sys.exit(done("THWP"))
