"""t_coopsave_soak.py (dev test, two bots in play, linked; NOTHING IS WRITTEN): rounds of own game, join, checkpoint, a death and
Restart, checkpoint, and back. Slot 4 stands in as the co-op save. Every write that reached the last step before the disk is
noted with the gate's answer.
    python -I t_coopsave_soak.py [rounds, 20]        (in the background, to a file: about 1.5 min a round)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import load_slot
from t_hostworld_menu_lib import FAKE

N = int(next(iter(sys.argv[1:]), "20"))
KIT = "coop8_kit.txt", "coop8_kit_runs.txt", "coop8_kit_slot4.txt", "coop8_coopsaves.txt", "coop8_coopsaves_backup.txt", "coop8_coopsave_now.txt"
before = saves()
lua("A", "CSP = {} for _, f in ipairs({ '%s' }) do CSP[f] = fs.read(f) or '' end return 1" % "', '".join(KIT))
lua("A", """CSK = { w = {} }
if not CSK_GATE then CSK_GATE = coop8_coopsave_may_write
    coop8_coopsave_may_write = function(slot)
        local coop = coop8_coopsave.coop or coop8_hostworld.borrowed
        local ok = CSK_GATE(slot)
        CSK.w[#CSK.w + 1] = (coop and 'coop' or 'own') .. ' ' .. tostring(slot) .. ' ' .. tostring(ok)
        return ok
    end
end
-- (the host isn't behind: the save's point is an early one)
coop8_coopsave.list = { [4] = { host = '2', stamp = coop8_coopsave_stamps()[4], chapter = 'Chapter2_1', step = 1 } }
fs.write('coop8_coopsaves.txt', coop8_coopsave_write_list(coop8_coopsave.list)) return 1""")
bad, seen = [], {}


def writes(where):
    for w in filter(None, lua("A", "local t = table.concat(CSK.w, ',') CSK.w = {} return t").split(",")):
        seen[w] = seen.get(w, 0) + 1
        if w not in ("coop 4 true", "own 0 true"):
            bad.append(where + ": " + w)


def autosave():
    lua("A", "local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(pcall(m.call, m, 'requestAutoSave'))")
    time.sleep(3)


def need(r, what, ok):
    if not ok:
        bad.append(f"round {r}: {what}")


try:
    for r in range(1, N + 1):
        t = time.time()
        lua("A", FAKE % "none")
        load_slot.main("A", "3")
        lua("A", "BOT_WALK.follow2 = false return 1")
        time.sleep(3)
        need(r, "own game", not info("A").get("borrowed"))
        autosave(); writes(f"round {r}, own game")
        lua("A", FAKE % "joined")
        time.sleep(2)
        lua("B", "BOT_WALK.follow2 = false coop8_join_force('host') coop8_join_state.role = 'host' return 1")
        s = info("A")["swaps"]
        asked = lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))")
        need(r, "join (asked " + asked + ")", into_play("A", swaps=s + 1) and info("A")["borrowed"])
        autosave(); writes(f"round {r}, the host's world")
        lua("A", "RT_GOD, RT_OFF, BOT_GOD_ON, coop8_revive_off = BOT_GOD_ON, coop8_revive_off, false, true coop8_revive.downed = false "
                 "coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        need(r, "game over", until("A", "return tostring(B.game_over())", 40))
        time.sleep(2)
        s = info("A")["swaps"]
        lua("A", "return B.retry()")
        need(r, "Restart", into_play("A", swaps=s + 1) and info("A")["borrowed"])
        lua("A", "BOT_GOD_ON, coop8_revive_off = RT_GOD, RT_OFF return 1")
        autosave(); writes(f"round {r}, after the Restart")
        print(f"round {r}: {time.time() - t:.0f} s, {len(bad)} bad {bad[-1:]}", flush=True)
finally:
    lua("A", "coop8_session_fake = nil if CSK_GATE then coop8_coopsave_may_write, CSK_GATE = CSK_GATE, nil end for f, t in pairs(CSP) do fs.write(f, t) end "
             "coop8_coopsave.list = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt')) coop8_kit.rec, coop8_kit.src, coop8_kit.player, coop8_kit.wanted = nil, nil, nil, false return 1")
    lua("B", "coop8_join_force(nil) return 1")
print("writes that reached the last step:", seen)
print("bad:", bad)
check(f"{N} rounds: co-op only to slot 4, our own only to slot 0", not bad and seen.get("coop 4 true", 0) >= 2 * N and seen.get("own 0 true", 0) >= N)
check("saves unchanged", saves() == before)
sys.exit(done("TCSOAK"))
