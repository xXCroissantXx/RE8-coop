"""t_mercs_end_lib.py (dev only): the end of a run, for the t_mercs_*.py tests."""
import time
from mercslib import *  # noqa: F401,F403
from t_mercs_areas_lib import LEAVE, GOAL, NEXT, clocks  # noqa: F401
KILL = """local go = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') local dc
for _, c in ipairs(coop8_elements(go:call('get_Components'))) do local ok, st = pcall(c.call, c, 'get_playerstatus') if ok and st then dc = st:call('get_damageController') break end end
dc:call('setHealth(System.Single, System.Single)', 1.0, dc:call('get_maxHealth') + 0.0) dc:call('addManualDamage(via.GameObject, System.Single)', go, 100000.0) return 'hit'"""
RESTART = "local c = coop8_mercs_mgr('MercenariesStageController') return tostring(pcall(c.call, c, 'onRestertStage', true, sdk.find_type_definition('app.MercenariesSavePattern'):get_field('Normal'):get_data(nil)))"
QUIT = "local c = coop8_mercs_mgr('MercenariesStageController') return tostring(pcall(c.call, c, 'onQuitTitle', true, sdk.find_type_definition('app.MercenariesSavePattern'):get_field('Normal'):get_data(nil)))"
TOTAL = "return tostring(coop8_mercs_mgr('ScoreManager'):call('get_totalScore'))"
STATE = KILL[:KILL.index("dc:call('setHealth")] + "return 'health ' .. tostring(dc:call('get_health')) .. ' dead ' .. tostring(dc:call('get_isDead')) .. ' downed ' .. tostring(coop8_revive.downed)"
FLOW = "return tostring(coop8_mercs_fld(coop8_mercs_mgr('GameFlowManager'), 'CurrentGameFlow'))"
TO_B = """local s = coop8_friend_pos(os.clock()) if not s then return 'no friend' end return tostring(B.warp(s.px + 0.7, s.py + 0.1, s.pz))"""


CLEAR = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, d in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.GUIRogueClearResult'))) or {}) do if d:call('get_GameObject'):call('get_DrawSelf') then %s end end return 'none'"""


def to_result(cs="AB"):
    """a run that is over: on to the stage's own result screen, as with the player's presses"""
    end = time.time() + 25
    while time.time() < end:
        st = {c: S(c) for c in cs}
        for c, s in st.items():
            if s.flow == 7: lua(c, NEXT)
        if all(s.flow == 12 and lua(c, CLEAR % "return 'shown'") == "shown" for c, s in st.items()):
            time.sleep(1.5); return True
        time.sleep(1)
    return check("the stage's result screen", False, st)


def menu_call(c, what):
    """Restart / Quit as that screen, or the pause menu, does it"""
    if S(c).flow == 12:
        return lua(c, CLEAR % ("return tostring(pcall(d.call, d, '%s'))" % ("onRestart" if what == RESTART else "onQuit")))
    return lua(c, what)


def fight(tag):
    """from wherever the two are, to an area being fought in"""
    end = time.time() + 30
    while time.time() < end:
        b, a = S("B"), S("A")
        if a.flow == b.flow == 1 and a.floor == b.floor and a.play and b.play:
            if min(a.left, b.left) > 171: time.sleep(max(a.left, b.left) - 171)       # (nobody can be hurt in the first seconds)
            return True
        for c, s in (("A", a), ("B", b)):
            if s.flow == 7: lua(c, NEXT)
        if a.flow == b.flow == 17 and a.play and b.play:
            lua("A", LEAVE); lua("B", LEAVE)
        elif 12 in (a.flow, b.flow) or 14 in (a.flow, b.flow):
            break
        time.sleep(1)
    return check(tag + ": in an area", False, (b, a))


def gods(on):
    for c in "AB":
        lua(c, "return tostring(B.god_%s())" % ("on" if on else "off"))
