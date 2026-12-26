"""t_mm_pointer.py: python -I t_mm_pointer.py B [two|item] (at the main menu): as t_pm_pointer.py, in the main menu's list: a page opened by a click on its 2nd / 3rd /
5th line: with the real pointer on each row, the selected line is that row. two / item: put_cursor's way, for the search. Real mouse (botkeys waits for the owner)."""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots, botkeys
from t_gamemenu_input import ROW_Y, RESTORE, SETUP, cursor_and_coop
c, how = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "")
lua = lambda s: str(v8bots.lua(c, s, 20)[1]).strip()
src = open(os.path.join(HERE, "..", "..", "reframework", "autorun", "coop8_gamemenu.lua"), encoding="utf-8").read()
if how:
    a = "local function put_cursor(sl, i)\n"
    assert src.count(a) == 1
    body = {"two": '    if all_in_view(sl) then pcall(sl.call, sl, "setCursorIndex(System.Int32, System.Boolean)", i, false)\n    pcall(sl.call, sl, "setSelectedIndex(System.Int32, System.Boolean)", i, false)\n    return end\n',
            "item": '    local row = coop8_elements(sl:call("get_Items"))[i + 1]\n    if row and sl:call("get_ScrollIndex") == 0 then sl:call("selectItem", row) return end\n'}[how]
    print("loaded", how, lua(src.replace(a, a + body) + "\nreturn 1"), flush=True)
PAGES = """TGI.register("main", function()
    local function page(t, sub)
        local l = {}
        for i = 1, 5 do l[i] = { label = t .. " " .. i, run = function() if sub then coop8_gamemenu_open("main", page("Inner", false)) end end } end
        return { title = t, lines = l }
    end
    return page("Outer", true) end) return 1"""
pick = lambda s: (lua(f"coop8_gamemenu_data.main.pending = {{ {s}, mouse = true }} return 1"), time.sleep(1.0))
bad = 0
try:
    print(lua(SETUP), lua(PAGES), lua('PMP_CLASS = "app.GUIMainMenu"\n' + open(os.path.join(HERE, "snip", "_pm_watch.lua"), encoding="utf-8").read()))
    coop = cursor_and_coop(c)[1]
    for at in (1, 2, 4):
        pick(f"open = true, row = {coop}"); pick(f"run = {at}")
        st = lua('local t = coop8_gamemenu_top("main") return tostring(t and t.title)')
        order = [4, 0, 1, 0, 2, 3]
        lua("PMP.rows, PMP.k = {}, nil return 1")
        botkeys.send(c, "seq", [x for r in order for x in (f"hover:0.5:{ROW_Y[r]}", "wait:0.8")])
        got = lua('return table.concat(PMP.rows, " ")').split()
        ok = st == "Inner" and got == [f"{r}>{r}" for r in order]; bad += not ok
        print("PASS" if ok else "FAIL", f"POINTER main menu, a page from line {at + 1} ({st}):", " ".join(got), flush=True)
        lua('for i = 1, 3 do coop8_gamemenu_back("main") end return 1'); time.sleep(1.2)
finally:
    lua('for i = 1, 3 do coop8_gamemenu_back("main") end PMP = nil return 1'); print(lua(RESTORE))
print(f"{3 - bad}/3")
