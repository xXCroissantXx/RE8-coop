"""merc_start.py (dev only): bot copies into The Mercenaries (Winters' Expansion's version), without keys: main menu -> the mode ->
its first-time "Save successful" box answered -> stage N (0 = The Village) in the Duke's shop. Only if the game's own DLC check says
the expansion is there. Nothing is saved (the bots' save guard blocks the mode's own save too).
    python -I merc_start.py AB [stage index]"""
import sys, time
from os.path import abspath, dirname, join
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua
from ch10_start import OWNED

PRE = """function MU(n) return sdk.find_type_definition('app.MercenariesUtility'):get_method('get_Cache' .. n):call(nil) end
function MF(o, n) if not o then return nil end local t = o:get_type_definition() local f
  while t and not f do f = t:get_field(n) or t:get_field('<' .. n .. '>k__BackingField') t = t:get_parent_type() end
  if not f then return nil end return f:get_data(o), f:get_name() end return 1"""
FLOW = "local g = MU('GameFlowManager') return g and (tostring(MF(g, 'CurrentGameFlow')) .. ' ' .. tostring(MF(g, 'SaveLoadFlowNo'))) or 'none'"
OK_BOX = """local w = MF(MF(MU('GameFlowManager'), 'DialogParameter'), 'work') if not w then return 'no box' end
local function put(n, v) local _, f = MF(w, n) w:set_field(f, v) end
put('result', sdk.find_type_definition('app.GUIDialogResult'):get_field('Button1'):get_data(nil)) put('isClosed', true)
put('status', sdk.find_type_definition('app.GUIDialog.Parameter.Status'):get_field('Closed'):get_data(nil))
local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, d in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.GUIDialog')))) do
  if d:call('get_GameObject'):call('get_DrawSelf') then pcall(d.call, d, 'closeDialog', nil) end end return 'answered'"""
WHERE = """local c = MU('MercenariesStageController') local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')
return tostring(MF(c, '_StageFlow')) .. ' floor ' .. tostring(MF(c, 'FloorNumber')) .. ' ' .. (p and p:call('get_Name') or '-')"""


# the mode's title picture away (a start by script leaves it drawn over the game)
TITLE_OFF = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, d in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.GUIRogueTitle'))) or {}) do pcall(function() d:call('get_order'):call('hide', false, true, true, nil) end) end return ''"""
CONFIRM = open(join(dirname(abspath(__file__)), "snip", "nk_confirm.lua"), encoding="utf-8").read()    # answers "Continue" after the load


def wait(c, code, ok, secs):
    end = time.time() + secs
    while time.time() < end:
        r = lua(c, code).strip()
        if ok(r):
            return r
        time.sleep(0.7)
    return None


def menu(c):
    """to the mode's own menu (the stage list); True when there"""
    if lua(c, OWNED).strip() != "true":
        print(c, "the game says the expansion isn't there"); return None
    lua(c, PRE)
    if lua(c, FLOW).strip() == "none":
        lua(c, "local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestBonusContentJump', "
               "'DLCRoot_GE/DLC05/DLC05_1/MercenariesPlusGE'))")
    end = time.time() + 45
    while time.time() < end:
        f = lua(c, FLOW).strip()
        if f.startswith("1 "):
            break
        if f == "0 12":
            time.sleep(1); print(c, "box", lua(c, OK_BOX).strip())
        time.sleep(1)
    else:
        print(c, "no title of the mode:", f); return None
    time.sleep(1)
    return True


def start(c, stage=0):
    if not menu(c):
        return None
    print(c, "confirm:", lua(c, CONFIRM).strip()[:80])
    print(c, "asked:", lua(c, f"""local g = MU('GameFlowManager') local d = coop8_elements(MF(MF(g, 'stageNameDefinition'), 'StageData'):call('ToArray'))[{stage + 1}]
local _, a = MF(g, 'CurrentStage') g:set_field(a, d:get_field('loadKey')) local _, b = MF(g, 'CurrentStageHash') g:set_field(b, d:get_field('StageIDHash'))
return tostring(d:get_field('loadKey')) .. ' ' .. tostring(pcall(g.call, g, 'requestLoad', {stage})) .. ' ' .. tostring(pcall(g.call, g, 'StartMercenaries'))""").strip())
    w = wait(c, WHERE, lambda r: r.startswith("17 ") and " pl" in r, 45)
    end = time.time() + 20
    while w and time.time() < end:                  # in play: the screen gone
        lua(c, TITLE_OFF)
        if lua(c, "return tostring(coop8_in_play())").strip() == "true":
            break
        time.sleep(0.7)
    print(c, w or ("NOT in the stage: " + lua(c, WHERE).strip() + " flow " + lua(c, FLOW).strip()), flush=True)
    return w


if __name__ == "__main__":
    for c in sys.argv[1]:
        start(c, int(sys.argv[2]) if len(sys.argv) > 2 else 0)
