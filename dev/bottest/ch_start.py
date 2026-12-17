"""ch_start.py (dev only): a bot copy at the start of any chapter, its map loaded: the game's own new-game start with a chapter
name (SceneTransitionManager.requestNewGameJump(chapter, true)) from the main menu. Nothing is saved (the bots' save guard).
    python -I ch_start.py B Chapter3_1 [fps|tps]"""
import sys, time
from os.path import abspath, dirname, join
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403

STATE = """local stm = sdk.get_managed_singleton('app.SceneTransitionManager')
local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')
local t = p and p:call('get_Transform'):call('get_Position')
local fl = {} for k, v in pairs(coop8_story_flows()) do fl[#fl + 1] = k .. '=' .. tostring(v) end table.sort(fl)
local env = sdk.get_managed_singleton('app.EnvSceneManager')
return json.dump_string({ run = stm:call('get_isRunningTransition'), loop = stm:get_field('MainLoopNo'), cur = stm:call('get_CurrentChapter'),
  target = stm:call('get_TargetChapter'), chapter = coop8_current_chapter(), play = coop8_in_play() == true, settled = coop8_settled(os.clock()) == true,
  event = coop8_event_running(os.clock()) == true, who = p and p:call('get_Name'), x = t and t.x, y = t and t.y, z = t and t.z, flows = table.concat(fl, ' ') })"""


def state(c):
    r = lua(c, STATE)
    try:
        return json.loads(r)
    except ValueError:
        return {"error": r[:200]}


def minimized(c):
    import ctypes
    from ctypes import wintypes
    u, pid, found = ctypes.windll.user32, int(sp.copy_pids().get(c) or 0), []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)
    def each(h, _):
        p = wintypes.DWORD(); u.GetWindowThreadProcessId(h, ctypes.byref(p))
        if p.value == pid and u.IsWindowVisible(h):
            found.append(bool(u.IsIconic(h)))
        return True
    u.EnumWindows(each, 0)
    return any(found)


def menu(c):
    # (bot_walk would warp the bot to its friend, in another chapter, the moment it is in play)
    lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
    lua(c, "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(stm.call, stm, 'requestMainMenuJump', false))")
    if not sp.wait_gui(c, "GUITitle", 120) and not sp.wait_gui(c, "GUIMainMenu", 5):
        # (seen once in ~75 trips, 2026-12-16, cause unknown: what the game is waiting for goes into the test's output)
        # (2026-12-16: its window had been minimized by a display change, and its picture was set up anew 70 times a second)
        # (2026-12-17: the title screen is asked for, an old one still closing is taken, and it closes: nothing is left. Only seen when
        #  these scripts start a game the moment the menu is there; asking again always helped)
        print(c, "stuck on the way to the main menu: window minimized", minimized(c), lua(c, snip("ch_stuck.lua")), "| drawn:", sp.gui_list(c).replace("\n", " "),
              "| title:", lua(c, "return TT and table.concat(TT.log, ' / ') or 'no trace'")[-900:], flush=True)
        lua(c, "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(stm.call, stm, 'requestMainMenuJump', false))")
        if not sp.wait_gui(c, "GUITitle", 60):
            return False
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            return True
    return False


def start(c, chapter, view=None, secs=200):
    if not menu(c):
        print(c, "no main menu"); return None
    tps = {"tps": "true", "fps": "false"}.get(view)
    if tps:
        lua(c, "local s, g = sdk.get_managed_singleton('app.SceneTransitionManager'), sdk.get_managed_singleton('app.GameRecordManager') "
               f"pcall(s.call, s, 'set_isBootTPSModeFlg', {tps}) pcall(g.call, g, 'setTPSMode', {tps}) return 1")
    print(c, chapter, "asked:", lua(c, f"local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestNewGameJump', '{chapter}', true))"), flush=True)
    time.sleep(3)
    ok = into_play(c, secs)
    for f in ["bot_prelude.lua", "snip/keep_unpaused.lua", "snip/_press.lua"]:
        lua(c, open(join(HERE, f), encoding="utf-8").read())
    lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.on = false BOT_WALK.follow2 = false return B.god_on()")
    s = state(c)
    print(c, "in play" if ok else "NOT in play", s, flush=True)
    return s if ok else None


def past_scenes(c, secs=150):
    """skips scenes the game's own way till none has run for 6 s; a state you play in (nothing to skip) ends it too"""
    end, quiet, skipped = time.time() + secs, None, 0
    while time.time() < end:
        r = lua(c, "local now = os.clock() return tostring(coop8_in_play() == true) .. ' ' .. tostring((coop8_cutscene_running and coop8_cutscene_running(now)) and true or false) "
                   ".. ' ' .. tostring(coop8_skip_scene('bot'))").split()
        if len(r) == 3 and r[2] == "true":
            skipped += 1
        if r[:2] == ["true", "false"]:
            quiet = quiet or time.time()
            if time.time() - quiet > 6:
                return True, skipped
        else:
            quiet = None
        time.sleep(1)
    return False, skipped


def to_a_room(c):
    """the new-game start leaves the player at chapter 2's first spot, with the chapter's own rooms loaded elsewhere: to one of
    their doors (or any saved object), a step beside it, where there is ground"""
    for anything in (False, True):
        lua(c, f"CH_ANY = {str(anything).lower()} return 1")
        for l in lua(c, snip("ch_doors.lua")).split("\n"):
            p = l.split()
            if len(p) < 6:
                continue
            x, y, z, fx, fz = (float(v) for v in p[:5])
            for side in (1.3, -1.3):
                lua(c, f"return B.warp({x + fx * side}, {y + 0.15}, {z + fz * side})")
                time.sleep(3)
                s = state(c)
                if s.get("play") and s.get("y") is not None and abs(s["y"] - y) < 1.2 and abs(s["x"] - x) < 4 and abs(s["z"] - z) < 4:
                    time.sleep(4)
                    if abs((state(c).get("y") or 999) - y) < 1.2:
                        return f"{p[5]} at {x:.1f} {y:.1f} {z:.1f}"
    return None


if __name__ == "__main__":
    sys.exit(0 if start(*sys.argv[1:4]) else 1)
