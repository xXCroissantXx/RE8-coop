"""t_lobbyscene_start.py (dev only): the game starts while the lobby's castle hall is loaded behind the main menu
(coop8_lobbyscene.lua). One bot. For the castle's own chapter (the game wants the folder we had on) and for another:
the hall is let go in the request's own call, the game comes up in play, nothing of ours is left; back at the menu the
hall loads again. Nothing is saved (the bots' save guard).
    python -I t_lobbyscene_start.py B"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch_start

FOLDER = """local function folder(path)
    local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
    local f = sc:call('get_FirstFolder')
    local i = 0
    for name in path:gmatch('[^/]+') do
        i = i + 1
        if i > 1 then f = f and f:call('get_Child') end
        local n = 0
        while f and n < 400 and f:call('get_Name') ~= name do f = f:call('get_Next') n = n + 1 end
        if not f then return nil end
    end
    return f
end
local function up(p) local f = folder(p) return f ~= nil and (f:call('get_Active') == true or f:call('get_Activating') == true) end
"""
ROWS = "{ { id = '1', name = 'P1', look = 'ethan', host = true }, { id = '2', name = 'P2', look = 'heisenberg' } }"
bad, n = [], 0


def want(what, ok, info=""):
    global n
    n += 1
    print(("ok   " if ok else "FAIL ") + what + (f": {info}" if info and not ok else ""), flush=True)
    if not ok:
        bad.append(what)


def hall_up(c, secs=20):
    lua(c, f"coop8_stage_fake_members = {ROWS} return 1")
    end = time.time() + secs
    while time.time() < end:
        if lua(c, "return coop8_lobbyscene_state().state") == "ready":
            return True
        time.sleep(0.5)
    return False


def one(c, chapter):
    if not ch_start.menu(c):
        want(f"{chapter}: at the main menu", False); return
    time.sleep(2)
    want(f"{chapter}: the hall is up at the menu", hall_up(c), lua(c, "return coop8_lobbyscene_state().state .. ' ' .. tostring(coop8_lobbyscene_state().waiting)"))
    time.sleep(2)
    r = lua(c, FOLDER + f"""local s = sdk.get_managed_singleton('app.SceneTransitionManager')
local ok = pcall(s.call, s, 'requestNewGameJump', '{chapter}', true)
return tostring(ok) .. ' ' .. coop8_lobbyscene_state().state""")
    want(f"{chapter}: let go in the request's own call", r == "true off", r)
    time.sleep(3)
    ok = into_play(c, 240)
    want(f"{chapter}: in play", bool(ok), str(ch_start.state(c))[:300])
    time.sleep(5)
    r = lua(c, FOLDER + "return coop8_lobbyscene_state().state .. ' ' .. tostring(up('Chapter/Chapter2_2')) .. ' ' .. tostring(up('Chapter/Chapter2_2/Chapter2_2_Light/Area02_time/Area02_morning/st11_017_MainHall_Pr2F'))"
                        " .. ' ' .. #coop8_stage_bodies() .. ' ' .. tostring(coop8_current_chapter())")
    p = r.split()
    want(f"{chapter}: our scene is off in play", p[:1] == ["off"], r)
    want(f"{chapter}: no lobby bodies in play", len(p) > 3 and p[3] == "0", r)
    if chapter == "Chapter2_2":
        want(f"{chapter}: the game's own castle chapter is on", len(p) > 1 and p[1] == "true", r)
    else:
        want(f"{chapter}: the castle's folder is not on", len(p) > 1 and p[1] == "false", r)
    # (the lobby softens the hall's light probes: nothing of that in the game's own castle)
    r = lua(c, "local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
               "local out = 'none' "
               "for _, x in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('via.render.LightProbes')))) do "
               "if x:call('get_GameObject'):call('get_Name') == 'st11_016_00_LightProbes_morning' then out = string.format('%.2f', x:call('get_Intensity')) end end "
               "return out .. ' ' .. tostring(coop8_lobbyscene_state().menu_lights_off)")
    want(f"{chapter}: the hall's light probes are the game's, the menu's lights not ours", r in ("none false", "1.00 false"), r)
    s = ch_start.state(c)
    want(f"{chapter}: the game runs (a player, the chapter)", bool(s.get("who")) and chapter in str(s.get("chapter")) + str(s.get("cur")), str(s)[:300])
    lua(c, "coop8_stage_fake_members = nil return 1")


def main(c):
    for chapter in ("Chapter2_2", "Chapter2_1"):
        one(c, chapter)
    # back at the menu: the hall again, and gone again
    if ch_start.menu(c):
        time.sleep(2)
        want("after a game: the hall is up again", hall_up(c), lua(c, "return coop8_lobbyscene_state().state"))
        lua(c, "coop8_stage_fake_members = nil return 1")
        time.sleep(2)
        r = lua(c, FOLDER + "local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
                            "local go = sc:call('findGameObject(System.String)', 'effect_snow') "
                            "return coop8_lobbyscene_state().state .. ' ' .. tostring(up('Chapter/Chapter2_2')) .. ' ' .. tostring(go and go:call('get_DrawSelf'))")
        want("after a game: off, the castle's folder off, the snow drawn", r == "off false true", r)
    else:
        want("back at the main menu", False)
    print(("PASS %d" % n) if not bad else ("FAIL %d of %d: " % (len(bad), n)) + "; ".join(bad), flush=True)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "B")
