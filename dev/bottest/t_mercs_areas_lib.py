"""t_mercs_areas_lib.py (dev only): what the t_mercs_*.py tests do in a stage."""
import time
from mercslib import lua, S
LEAVE = "local c = coop8_mercs_mgr('MercenariesStageController') return tostring(pcall(c.call, c, 'requestTransitionArea'))"
GOAL = "local g = coop8_mercs_mgr('GoalManager') g:call('onInteractedGoal') " + LEAVE
SCORE = "local s = coop8_mercs_mgr('ScoreManager') local F = coop8_mercs_fld return string.format('%s area %s time %s money %s', tostring(s:call('get_totalScore')), tostring(s:call('get_currentAreaScore')), tostring(s:call('get_currentAreaTimeScore')), tostring(s:call('get_currentAreaEarnedMoneyScore')))"
NEXT = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, d in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.GUIRogueFloorResult'))) or {}) do pcall(d.call, d, 'onNext') end return ''"""


def clocks():
    t0 = time.time(); a = S("A").left; b = S("B").left; a2 = S("A").left
    return (a + a2) / 2 - b                       # (A read before and after B: the same moment)
