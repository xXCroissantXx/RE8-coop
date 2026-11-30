"""t_gamemenu_input.py (dev test, plan Task 2 RF2 / RF3): the Co-op line and a page with the REAL mouse and keyboard
in a bot copy at the main menu (keys and clicks only to that copy's window, only after the owner has been idle; see
botkeys.py). A test page is registered first (lines One / Two / Back).

    python -I t_gamemenu_input.py B

Steps: click Co-op (the line under Continue since 2026-11-29: its row is read from the game) -> the page, its cursor on
the clicked row (the pointer didn't move); click "Two" -> its line ran; Esc -> the game's list again, still in the main
menu; click Co-op again, Up Up Enter -> "One" ran; the page's Back line -> the game's list. Prints PASS / FAIL lines,
"TGI n/m".
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

ROW_Y = [0.552, 0.599, 0.645, 0.691, 0.737, 0.784, 0.830]     # the list's seven rows (window fractions, 1128x634)
SETUP = """
-- the menu script's own register (an earlier run's stub is not it; the script reloaded since: its new one)
local real = coop8_gamemenu_register
if TGI_STUB and real == TGI_STUB then real = TGI.register end
TGI = { ran = nil, register = real }
TGI.register("main", function()
    return { title = "Test", lines = {
        { label = "One", hint = "the first line", run = function() TGI.ran = 1 end },
        { label = "Two", hint = "the second line", run = function() TGI.ran = 2 end },
        { label = "Back", hint = "back", run = function() coop8_gamemenu_back("main") end } } }
end)
TGI_STUB = function() end
coop8_gamemenu_register = TGI_STUB             -- the lobby script's own page waits while this test runs
return "registered"
"""
RESTORE = 'if TGI and TGI.register then coop8_gamemenu_register = TGI.register end TGI = nil return "restored"'

STATE = """
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
local m = go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local drawn = go and go:call("get_DrawSelf")
local sl = m and m:call("get_scrollList")
return string.format("%s|%s|%s|%s|%s|%s", tostring(coop8_gamemenu_state("main")), tostring(TGI and TGI.ran), tostring(drawn),
    tostring(sl and sl:call("get_ItemCount")), tostring(sl and sl:call("get_SelectedIndex")),
    tostring(coop8_gamemenu_data.main.coop_index))
"""


def state(c):
    ok, r = v8bots.lua(c, STATE, 15)
    parts = str(r).strip().split("|") + ["?"] * 6
    return parts[0], parts[1], parts[2], parts[3]


def cursor_and_coop(c):
    ok, r = v8bots.lua(c, STATE, 15)
    parts = str(r).strip().split("|") + ["?"] * 6
    return parts[4], parts[5]


def main(c):
    rows = []

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    print(v8bots.lua(c, SETUP, 15))
    coop = int(cursor_and_coop(c)[1])
    botkeys.send(c, "click", ["0.501", str(ROW_Y[coop])])
    time.sleep(1.0)
    st, ran, drawn, n = state(c)
    cur = cursor_and_coop(c)[0]
    want = str(min(coop, 2))                        # the clicked row, within the page's three lines
    check("click Co-op opens the page, the cursor on the clicked row", st == "page" and n == "3" and cur == want,
          f"state={st} rows={n} cursor={cur} (wanted {want})")
    botkeys.send(c, "click", ["0.501", str(ROW_Y[1])])
    time.sleep(1.0)
    st, ran, drawn, n = state(c)
    check("click a page line runs it", ran == "2" and st == "page", f"ran={ran} state={st}")
    botkeys.send(c, "esc", [])
    time.sleep(1.0)
    st, ran, drawn, n = state(c)
    check("Esc on a page: the game's list, still in the main menu (RF3)", st == "game" and drawn == "true" and n == "7",
          f"state={st} menu drawn={drawn} rows={n}")
    botkeys.send(c, "click", ["0.501", str(ROW_Y[coop])])
    time.sleep(1.0)
    v8bots.lua(c, "TGI.ran = nil return 1", 10)
    cur = int(cursor_and_coop(c)[0])                # the clicked row (see above); keys from there up to "One"
    keys = ["up"] * cur + ["enter"]
    botkeys.send(c, keys[0], keys[1:])
    time.sleep(1.0)
    st, ran, drawn, n = state(c)
    check("Enter on a page line runs it", ran == "1" and st == "page", f"ran={ran} state={st}")
    botkeys.send(c, "click", ["0.501", str(ROW_Y[2])])  # "Back"
    time.sleep(1.0)
    st, ran, drawn, n = state(c)
    check("the page's Back line: the game's list", st == "game" and n == "7", f"state={st} rows={n}")
    v8bots.lua(c, RESTORE, 10)
    print(f"TGI {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
