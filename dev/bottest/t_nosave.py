"""t_nosave.py (dev test): the Co-op line and its page on a main menu without a save, with the REAL mouse and keys in a
bot copy (keys and clicks only to that copy's window, only after the owner has been idle; see botkeys.py).

    python -I t_nosave.py B

Bot copies have saves, so the test makes the list one: Continue, Load Game and the Co-op entry taken out of the game's
list, then the game's own setup run, which puts Co-op back first (no Continue). The Co-op page (6 lines) is then
longer than the list (5): the list grows for it and shrinks after. Checks (review 2026-11-29):
  TNS1  the Co-op line first, the game's lines after it in their order
  TNS2  hovering each line selects it
  TNS3  a click on Co-op opens the page; its Back line (below the game's lines) clicked: the list again, the cursor
        on Co-op, the list its own length again
  TNS4  a click there again without moving (no line under the pointer now): nothing opens
  TNS5  Co-op clicked again: the page; Esc: the list, the Co-op line still labelled
The copy is restarted afterwards for other tests (its list stays changed until the menu is opened again).
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402
import t_coop_reopen as t  # noqa: E402

CONTINUE, LOAD, NEW, OPTIONS = 3262971958, 1897732989, 3589534347, 1066986038
MAKE_NOSAVE = """
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local l = m:get_field("selectMenuList")
local S = coop8_gamemenu_data.main
if S.coop_index then l:call("RemoveAt", S.coop_index) end               -- our entry
for i = l:call("get_Count") - 1, 0, -1 do
    local ty = m:call("getMenuType", i)
    if ty == %d or ty == %d then l:call("RemoveAt", i) end               -- Continue, Load Game
end
S.added, S.coop_index = nil, nil
local sl = m:call("get_scrollList")
sl:call("set_ItemCount", l:call("get_Count"))
m:call("setupScrollList")                                                 -- the game's setup: our pre-hook adds Co-op
return "list " .. l:call("get_Count") .. ", Co-op at " .. tostring(S.coop_index)
""" % (CONTINUE, LOAD)
LABEL = """
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local items = m:call("get_scrollList"):call("get_Items"):get_elements()
local S = coop8_gamemenu_data.main
local c = items[(S.coop_index or 0) + 1]:call("get_Child")
while c and c:call("get_Name") ~= "m_name" do c = c:call("get_Next") end
return tostring(c and c:call("get_Message")) .. "|" .. tostring(m:get_field("selectMenuList"):call("get_Count")) .. "|" .. tostring(S.extra)
"""


def main(c):
    rows = []

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    print(v8bots.lua(c, MAKE_NOSAVE, 20))
    time.sleep(1.0)
    types, coop, st, sel = t.info(c)
    game = [x for i, x in enumerate(types) if i != coop]
    check("TNS1 Co-op first, the game's lines after it", coop == 0 and types[0] == OPTIONS and CONTINUE not in game
          and LOAD not in game and NEW in game, f"Co-op at {coop}, list {types}")
    n = len(types)

    bad = []
    for i in range(n):
        botkeys.send(c, "hover", ["0.501", t.row_y(i)])
        s = t.info(c)[3]
        if s != str(i):
            bad.append(f"row {i + 1} -> cursor {s}")
    check("TNS2 hovering each line selects it", not bad, ", ".join(bad) or f"all {n} rows")

    # the Co-op page has 6 lines (no session): Back is its 6th, below the 5 game lines
    log = t.run_seq(c, [f"click:0.501:{t.row_y(0)}", "wait:1.5", f"click:0.501:{t.row_y(5)}", "wait:1.5"])
    label, count, extra = (str(v8bots.lua(c, LABEL, 15)[1]).split("|") + ["?"] * 3)[:3]
    last = log.split(" > ")[-1]
    check("TNS3 Co-op, then its Back line below the game's lines: the list, the cursor on Co-op", "page" in log
          and last.startswith("game 0") and t.settled(log) and count == str(n) and extra == "0" and label == "Co-op",
          f"{log} (list {count}, extra {extra}, row 1 '{label}')")

    before = set(str(v8bots.lua(c, t.GUIS, 15)[1]).split(","))
    log = t.run_seq(c, ["clickhere", "wait:1.5"])
    after = set(str(v8bots.lua(c, t.GUIS, 15)[1]).split(","))
    check("TNS4 a click there again without moving: nothing opens", "page" not in log and after <= before
          and t.settled(log), f"{log} (new screens: {sorted(after - before)})")

    log = t.run_seq(c, [f"click:0.501:{t.row_y(0)}", "wait:1.5", "esc", "wait:1.5"])
    label, count, extra = (str(v8bots.lua(c, LABEL, 15)[1]).split("|") + ["?"] * 3)[:3]
    check("TNS5 Co-op again, Esc: the list, Co-op still labelled", "page" in log and log.split(" > ")[-1].startswith("game")
          and label == "Co-op" and count == str(n) and t.settled(log), f"{log} (row 1 '{label}', list {count})")
    t.recover(c, log)
    print(f"TNS {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
