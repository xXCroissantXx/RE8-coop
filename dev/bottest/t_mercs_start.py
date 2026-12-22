"""t_mercs_start.py (dev test, 2026-12-22): The Mercenaries started together from the lobby (coop8_mercs.lua). Both copies at the main
menu. The host's line opens the mode; its stage takes the guest along, who picks a character on the game's own screen; both stand in
the shop, in one run, on one stage. python -I t_mercs_start.py [stage index]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mercslib import *  # noqa: E402,F401,F403
stage = int(sys.argv[1]) if len(sys.argv) > 1 else 0
r = start_together(stage)
if r and r is not True:
    b, a = r
    check("both in the shop", a.flow == b.flow == 17 and a.play and b.play, (b, a))
    check("one run", a.run == b.run != "nil" and a.run != "own", (b.run, a.run))
    name = "return tostring(MF(MU('GameFlowManager'), 'CurrentStage'))"
    check("the same stage", lua("A", name) == lua("B", name) != "", (lua("B", name), lua("A", name)))
    time.sleep(6)
    for c in "AB":
        p = lua(c, "local p = coop8_mercs.peers[1] return tostring(p and p.state) .. ' ' .. tostring(p and p.floor) .. ' ' .. tostring(coop8_mercs_party())")
        check(f"{c} knows the other is in it", p.split() == ["in", "0", "true"], p)
    till("A", "return tostring(coop8_join_role())", lambda r: r == "guest", 15)
    check("the roles", (lua("B", "return tostring(coop8_join_role())"), lua("A", "return tostring(coop8_join_role())")) == ("host", "guest"),
          (lua("B", "return tostring(coop8_join_role())"), lua("A", "return tostring(coop8_join_role())")))
    check("the chapter's words", lua("B", "return coop8_chapter_label(coop8_current_chapter())") == "The Mercenaries")
    drawn = """local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') local r = ''
for _, c in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('via.gui.GUI')))) do local g = c:call('get_GameObject') local n = g:call('get_Name')
if (n:find('Title') or n:find('MainMenu') or n:find('CharacterSelect')) and g:call('get_DrawSelf') then r = r .. n .. ' ' end end return r"""
    check("none of the mode's menus left over the guest's game", lua("A", drawn) == "", lua("A", drawn))
end("TMS")
