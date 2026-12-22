"""t_mercs_menus.py (dev test, 2026-12-22): the host moves on while the guest has one of the game's screens open.
Both copies in one run. Parts: ability, clock, timeup, shop"""
import os, sys, time, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
PARTS = sys.argv[1:] or ["ability", "clock", "timeup", "shop"]
ORBS = re.search(r'ORBS = """(.*?)"""', open("t_mercs_things.py", encoding="utf-8").read(), re.S).group(1)
DRAWN = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') local r = ''
for _, c in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('via.gui.GUI')))) do local g = c:call('get_GameObject') if g:call('get_DrawSelf') then r = r .. g:call('get_Name') .. ' ' end end
local gm = sdk.get_managed_singleton('app.GUIManager') return r .. '| top ' .. tostring(gm:get_field('exclusiveArrayLastIndex'))"""
SHOP = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, c in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.InteractNormal'))) or {}) do if c:call('get_GameObject'):call('get_Name') == 'InteractShop' and c:call('get_Enabled') then
  return tostring(pcall(c.call, c, 'OnSuccessInteract', B.player())) end end return 'no shop'"""


HIDE = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local r = '' for _, t in ipairs({%s}) do for _, d in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof(t)))) do
if d:call('get_GameObject'):call('get_DrawSelf') then r = r .. tostring(pcall(function() d:call('get_order'):call('hide', false, true, true, nil) end)) end end end return r"""


def shop():
    for c in "AB":
        if S(c).flow == 7: lua(c, NEXT)
    return until("BA", lambda s: s.flow == 17 and s.play, 25)


def restart():
    b4 = S("B").run
    menu_call("B", RESTART)
    return until("BA", lambda s: s.flow == 17 and s.floor == 0 and s.play and s.run != b4, 30)


for c in "AB":
    lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); loads_on(c); lua(c, "return B.god_on()")
if "ability" in PARTS and fight("ability"):
    lua("A", ORBS % "app.MercenariesAbilityItemController" + "return tostring(pcall(out[1].o.call, out[1].o, 'onInteract'))"); time.sleep(3)
    print("   guest:", lua("A", DRAWN)[-300:])
    lua("B", GOAL); b, a = until("BA", lambda s: s.flow == 7, 15)
    check("the area ends for a guest who is choosing an ability", a.flow == b.flow == 7, (b, a))
    b, a = shop(); check("and they reach the shop", a.flow == b.flow == 17 and a.floor == b.floor, (b, a))
    print("   guest:", lua("A", DRAWN)[-300:])
    check("and the next area", fight("ability, after") is True)
if "clock" in PARTS and fight("clock"):
    # choosing an ability stops that player's game clock: the run's goes on, and they are back on it after
    for who, other in ("AB", "BA"):
        t0 = time.time(); a0, b0 = S("A").left, S("B").left
        lua(who, ORBS % "app.MercenariesAbilityItemController" + f"return tostring(pcall(out[{1 if who == 'A' else 2}].o.call, out[{1 if who == 'A' else 2}].o, 'onInteract'))"); time.sleep(6)
        a, b, dt = S("A").left, S("B").left, time.time() - t0
        print(f"   {who} choosing for {dt:.1f} s: guest {a - a0:+.1f} s, host {b - b0:+.1f} s, apart {a - b:+.2f}")
        check(f"one clock while {'the guest' if who == 'A' else 'the host'} chooses", abs(a - b) < 1.0, f"{a - b:+.2f} s")
        print("   closes:", lua(who, HIDE % "'app.GUIRogueRewardDialog'")); time.sleep(3)
        a, b = S("A").left, S("B").left
        check("and one clock after it", abs(a - b) < 0.5, f"{a - b:+.2f} s")
if "timeup" in PARTS and fight("timeup"):
    lua("B", ORBS % "app.MercenariesAbilityItemController" + "return tostring(pcall(out[1].o.call, out[1].o, 'onInteract'))"); time.sleep(3)
    for c in "AB":
        lua(c, "local t = coop8_mercs_mgr('TimeController') local _, f = MF(t, 'AdjustTimeSec') t:set_field(f, MF(t, 'AdjustTimeSec') - t:call('get_remainTimeSec') + 3.0) return ''")
    b, a = until("BA", lambda s: s.flow in (14, 7), 12)
    check("time runs out for both, the host still choosing an ability", a.flow in (14, 7) and b.flow in (14, 7), (b, a))
    print("   host:", lua("B", DRAWN)[-300:])
    to_result(); b, a = restart()
    check("and the run can be restarted", a.flow == b.flow == 17 and a.run == b.run, (b, a))
    left = lua("B", DRAWN); check("with nothing left open for the host", left.endswith("top 0"), left[-300:])
if "shop" in PARTS:
    restart(); time.sleep(2)
    print("   opens Duke's shop:", lua("A", SHOP)); time.sleep(4); print("   guest:", lua("A", DRAWN)[-300:])
    b, a = restart()
    check("a guest at Duke's shop restarts with the host", a.flow == b.flow == 17 and a.run == b.run, (b, a))
    left = lua("A", DRAWN)
    check("no screen of the last run is left open", "GUIShop" not in left and "RewardDialog" not in left and left.endswith("top 0"), left[-300:])
    check("and plays on", fight("shop, after") is True)
end("TMM")
