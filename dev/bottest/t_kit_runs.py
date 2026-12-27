"""t_kit_runs.py (dev, one bot in the real game): whose Lei goes into which save (coop8_kit.lua, a record for each playthrough; v0.7.1's fix).
Real loads, a real New Game, a real Continue, a real game over and Restart. Nothing is saved (the bots' save guard): "our game was just written
to slot n" is told to the kit as coop8_coopsave_may_write does it, and slot n's real time stamp stands for the new one.
    python -I t_kit_runs.py B [first|all]        first: only the bug (a New Game, then an older playthrough's save); v0.7.0 fails it"""
import os, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch_start, load_slot, tps_continue
c = sys.argv[1]; every = sys.argv[2:3] != ["first"]
before = saves()
IM = INV + "local inv = INV(sdk.get_managed_singleton('app.InventoryManager')) "
def money(): return int(lua(c, IM + "return tostring(inv:call('getMoney'))"))
def weapons(): return lua(c, IM + "local s, o = coop8_kit_snapshot(inv), {} for id in pairs(s.weapons) do o[#o + 1] = id end table.sort(o) return table.concat(o, ' ')")
def run(): return lua(c, "return tostring(coop8_kit.run)")
def following(): return until(c, "return tostring(coop8_kit.applied == true and coop8_kit.wanted == false)", 40)
def earn(n):
    lua(c, IM + "inv:call('setMoney', %d) return 1" % n); time.sleep(5)          # (the record is read every 2 s)
def wrote(*slots):
    lua(c, "if coop8_kit_on_own_write then for _, n in ipairs({ %s }) do coop8_kit_on_own_write(n, 0) end end return 1" % ", ".join(map(str, slots))); time.sleep(2)
def load(slot):
    load_slot.main(c, str(slot)); following(); time.sleep(2); return money()
def new_game():
    ch_start.start(c, "Chapter2_1", "fps"); following(); time.sleep(1); return money()
def cont():
    os.environ["VIEW"] = "fps"; tps_continue.main(c); following(); time.sleep(2); return money()

lua(c, "coop8_kit.rec, coop8_kit.src, coop8_kit.player = {}, 'own', nil if coop8_kit.runs then coop8_kit.run, coop8_kit.runs, coop8_kit.writes = 0, {}, {} fs.write('coop8_kit_runs.txt', '') end "
       "fs.write('coop8_kit.txt', 'kit 1\\n') return 1")
slots = [int(x) for x in lua(c, "local o = {} for n in pairs(coop8_coopsave_stamps(0) or {}) do o[#o + 1] = n end table.sort(o) return table.concat(o, ' ')").split()]
print("the main story's used slots:", slots, flush=True)
other = [s for s in slots if s not in (0, 3)][-1]
own = load(3); guns = weapons()
print(f"slot 3 itself: {own} Lei, weapons {guns}", flush=True)
earn(own + 111); wrote(3)
check("slot 3 again: what was earned since is kept", load(3) == own + 111, money())
fresh = new_game(); r1 = run()
check("a New Game starts with its own Lei", fresh not in (own, own + 111), fresh)
earn(77777); wrote(other)
got = load(3)
check("then the older playthrough's save: its own Lei", got == own + 111, f"{got}, wanted {own + 111}")
check("  and its own weapons", weapons() == guns, weapons())
if every:
    check(f"back to the new one (slot {other})", load(other) == 77777, money())
    # (asked for as slot -1, but by the time a save is applied the game has put its pick there: slot 5 here, the newest; 2026-12-27)
    got = cont()
    picked = lua(c, "return tostring(sdk.get_managed_singleton('app.SaveLoadManager'):get_field('<slotIndex>k__BackingField'))")
    want = {str(other): 77777, "3": own + 111}.get(picked)
    check("Continue with two playthroughs: the picked save's own playthrough", got == want if want else got not in (77777, own + 111), f"slot {picked}, {got} Lei, playthrough {run()}")
    lua(c, f"coop8_kit.runs[{picked}].stamp = 1 return 1")
    got = cont()
    check("Continue to a save the list doesn't know: its own Lei", got not in (77777, own + 111), f"{got} Lei, playthrough {run()}")
    earn(4242); wrote(*slots); r = run()
    check("Continue when every save is of one playthrough: its record", cont() == 4242, f"{money()} Lei, playthrough {run()}")
    check("  still the same playthrough", run() == r, run())
    for known in (True, False):
        if not known:
            lua(c, f"coop8_kit.runs[{picked}].stamp = 1 return 1")     # (the save it goes back to: not known)
        earn(1111); r = run()
        lua(c, "RT_GOD, RT_OFF, BOT_GOD_ON, coop8_revive_off = BOT_GOD_ON, coop8_revive_off, false, true coop8_revive.downed = false coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() "
               "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        over = until(c, "return tostring(B.game_over())", 40); time.sleep(3)
        lua(c, "return B.retry()"); ok = into_play(c); following(); time.sleep(3)
        got = money()
        check(f"a Restart ({'its save known' if known else 'its save not known'}): the save's own Lei", over and ok and got not in (1111, 77777), f"{got} Lei, playthrough {r} -> {run()}")
        REC = "local s = coop8_kit_state() return tostring(s.rec[s.inv] and s.rec[s.inv].money)"
        t = time.time(); until(c, REC, 15, str(got), 0.5)
        check("  and the record follows it", lua(c, REC) == str(got), f"{lua(c, REC)} after {time.time() - t:.1f} s more")
        lua(c, "BOT_GOD_ON, coop8_revive_off = RT_GOD, RT_OFF return 1")
    earn(3333); wrote(other)
    check("after that Restart: saved and loaded, its Lei kept", load(other) == 3333, money())
print(lua(c, "return tostring(fs.read('coop8_kit_runs.txt'))"))
check("saves unchanged", saves() == before)
print("PASS" if all(ROWS) else "FAIL", f"{sum(ROWS)}/{len(ROWS)}")
