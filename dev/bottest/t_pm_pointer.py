"""t_pm_pointer.py: python -I t_pm_pointer.py B [two|item]: the pause menu's pages opened by a click on their 2nd, 3rd, 4th line: with the real pointer on each
row, the selected line is that row (bot B 2026-12-26: "On screen" opened by a click took its second line for its first). two / item: put_cursor's way, for the
search; without it, the script the game runs. Real mouse (botkeys waits for the owner)."""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots, botkeys
from t_pausemenu_input import state
c, how = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "")
lua = lambda s: str(v8bots.lua(c, s, 20)[1]).strip()
pick = lambda i, op=False: (lua(f"coop8_pausemenu_data.pending = {{ {'open = true, row' if op else 'run'} = {i}, mouse = true }} return 1"), time.sleep(0.9))
src = open(os.path.join(HERE, "..", "..", "reframework", "autorun", "coop8_pausemenu.lua"), encoding="utf-8").read()
if how:
    a = "local function put_cursor(sl, i)\n"
    assert src.count(a) == 1
    body = {"two": '    pcall(sl.call, sl, "setCursorIndex(System.Int32, System.Boolean)", i, false)\n    pcall(sl.call, sl, "setSelectedIndex(System.Int32, System.Boolean)", i, false)\n    if true then return end\n',
            "item": '    local row = coop8_elements(sl:call("get_Items"))[i + 1]\n    if row and sl:call("get_ScrollIndex") == 0 then sl:call("selectItem", row) return end\n'}[how]
    print("loaded", how, lua(src.replace(a, a + body) + "\nreturn 1"))
def open_pause():
    """the pause menu open (the first Esc to a game just started can be lost)"""
    for _ in range(3):
        if state(c).get("drawn") == "true": return True
        botkeys.send(c, "seq", ["esc", "wait:2"])
    return state(c).get("drawn") == "true"
def row_y():
    """each row's middle, as a fraction of the window (the rows sit half a row lower the first time the menu opens)"""
    return [(float(y) + 32) / 1080 for y in lua("""local go = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene"):call("findGameObject(System.String)", "GUIPause")
        local s = {} for _, r in ipairs(coop8_elements(go:call("getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu")):call("get_scrollList"):call("get_Items"))) do s[#s + 1] = tostring(r:call("get_GlobalPosition").y) end return table.concat(s, " ")""").split()]
bad = 0
lua('if bot and bot.unpause then bot.unpause.on = false end return 1')
try:
    print(lua(open(os.path.join(HERE, "snip", "_pm_watch.lua"), encoding="utf-8").read()))
    if not open_pause(): raise SystemExit("the pause menu did not open")
    for name, path in (("On screen, from the 2nd line", (3, 1)), ("Your character, from the 3rd", (3, 2)), ("Settings, from the 4th", (3,))):
        pick(2, True)
        for i in path: pick(i)
        st = state(c); n = int(st.get("count", 0)); Y = row_y()
        order = [r for r in (n - 1, 0, 1, 0, 2, 3) if r < n]
        lua("PMP.rows, PMP.k = {}, nil return 1")
        botkeys.send(c, "seq", [x for r in order for x in (f"hover:0.5:{Y[r]}", "wait:0.8")])
        got = lua('return table.concat(PMP.rows, " ")').split()
        ok = got == [f"{r}>{r}" for r in order]; bad += not ok
        print("PASS" if ok else "FAIL", "POINTER", name, f"({st.get('top')}, {n} lines):", " ".join(got), flush=True)
        lua("for i = 1, 3 do coop8_pausemenu_back() end return 1"); time.sleep(1.2)
    Y = row_y()                                      # and by real clicks: Co-op, Settings, On screen
    lua("PMP.rows, PMP.k = {}, nil return 1")
    botkeys.send(c, "seq", [f"click:0.5:{Y[2]}", "wait:1.2", f"click:0.5:{Y[3]}", "wait:1.2", f"click:0.5:{Y[1]}", "wait:1.2"]
                 + [x for r in (4, 0, 1, 0, 2, 3) for x in (f"hover:0.5:{Y[r]}", "wait:0.8")])
    got, top = lua('return table.concat(PMP.rows, " ")').split(), state(c).get("top")
    ok = top == "On_screen" and got[-6:] == ["4>4", "0>0", "1>1", "0>0", "2>2", "3>3"]; bad += not ok
    print("PASS" if ok else "FAIL", f"POINTER real clicks ({top}):", " ".join(got), flush=True)
finally:
    lua('for i = 1, 3 do coop8_pausemenu_back() end PMP = nil if bot and bot.unpause then bot.unpause.on = true end return 1')
print(f"{4 - bad}/4")
