"""ch10_start.py (dev only): bot copies at the start of a chapter of Shadows of Rose (Winters' Expansion, "Chapter 10"), the game's
own way: from the main menu the expansion's boot folder, its menu, then requestNewGameJumpCh10(chapter, true). Only if the game's
own DLC check says the expansion is there. Nothing is saved (the bots' save guard).
    python -I ch10_start.py AB Chapter10_1        (Chapter10_0 .. Chapter10_6, 10_2_1 .. 10_2_5, 10_10 .. 10_13)"""
import sys, time
from os.path import abspath, dirname, join
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403

OWNED = """local d, t = sdk.get_managed_singleton('app.DLCManager'), sdk.find_type_definition('app.DLC')
return tostring(d:call('isActive', t:get_field('DLC05Hash'):get_data(nil)))"""
WHERE = """local s = sdk.get_managed_singleton('app.Ch10SceneTransitionManager') local p = sdk.get_managed_singleton('app.PropsManager')
p = p and p:get_field('<Player>k__BackingField') local t = p and p:call('get_Transform'):call('get_Position')
return tostring(s and s:call('get_CurrentView')) .. ' ' .. tostring(coop8_current_chapter()) .. ' play=' .. tostring(coop8_in_play()) .. ' '
  .. (t and string.format('%s %.2f %.2f %.2f', p:call('get_Name'), t.x, t.y, t.z) or '-')"""


def wait(c, want, secs):
    end = time.time() + secs
    while time.time() < end:
        w = lua(c, WHERE)
        if want in w:
            return w
        time.sleep(1)
    return None


def start(c, chapter):
    if lua(c, OWNED).strip() != "true":
        print(c, "the game says the expansion isn't there"); return None
    lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
    if "DLC05_2" not in lua(c, WHERE):
        lua(c, "local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestBonusContentJump', 'DLCRoot_GE/DLC05/DLC05_2/Chapter10Boot'))")
        if not wait(c, "Chapter10MainMenu", 60):
            print(c, "no expansion menu", lua(c, WHERE)); return None
        time.sleep(2)
    print(c, chapter, "asked:", lua(c, f"local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestNewGameJumpCh10', '{chapter}', true))"), flush=True)
    time.sleep(4)
    w = wait(c, "play=true pl", 75)
    print(c, w or ("NOT in play " + lua(c, WHERE)), flush=True)
    for f in ("bot_prelude.lua", "snip/keep_unpaused.lua", "snip/_press.lua"):       # (as load_slot.py)
        lua(c, open(join(dirname(abspath(__file__)), f), encoding="utf-8").read())
    return w


if __name__ == "__main__":
    for c in sys.argv[1]:
        start(c, sys.argv[2] if len(sys.argv) > 2 else "Chapter10_0")
