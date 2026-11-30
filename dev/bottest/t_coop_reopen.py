"""t_coop_reopen.py (dev test): the Co-op line and its pages with the REAL mouse and keyboard in a bot copy at the main
menu (keys and clicks only to that copy's window, only after the owner has been idle; see botkeys.py).

The owner's report (2026-11-29, mouse and keyboard): open Co-op, back out (Esc, or the page's Back line), click Co-op
again -> the game's difficulty screen (New Game), every time, until the game restarted. Cause: the game moves its cursor
to the row under the mouse only when the mouse moves, and a click takes the cursor's row; the pages reset the cursor
under a mouse that hadn't moved (to New Game's row).

    python -I t_coop_reopen.py B

A watcher in the game writes down every change of (page or game list, cursor row, difficulty screen shown) while a
sequence of clicks and keys runs in one go (botkeys "seq"), so a click "without moving" is a real one. Checks:
  TCR1  click Co-op, Esc, click again without moving -> the page again, never the difficulty screen
  TCR2  click Co-op, click its Back line without moving (a test page whose Back sits on Co-op's row), click again
        without moving -> the list, then the page again
  TCR3  keyboard: Enter on Co-op, Esc -> the cursor on the Co-op line, Enter -> the page again
  TCR4  a right click on a page goes back to the game's list (the game's own sub-screens: right click = Back)
  TCR7  a right click on a page opened from another, then a click without moving: the line under the pointer runs,
        not the one the page was opened from (review 2026-11-29)
  TCR8  a click on the game's own Options line (its click zone now under a key of our own) opens the game's Options,
        not the co-op page
  TCR5  the Co-op line sits right under Continue; the game's own lines keep their order
  TCR6  hovering each line (real mouse moves) selects it, the Co-op line and Options included
Prints PASS / FAIL lines and "TCR n/m". A difficulty screen that opens is closed with a right click.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

ROW_Y0, ROW_DY = 0.552, 0.0464        # the main menu's first row and row pitch (window fractions, 16:9)
CONTINUE, NEW, LOAD, OPTIONS = 3262971958, 3589534347, 1897732989, 1066986038

WATCH = """
TCR = TCR or {}
TCR.log, TCR.last, TCR.on = {}, nil, true
if not TCR.hooked then
    TCR.hooked = true
    re.on_frame(function()
        if not TCR.on then return end
        local ok, s = pcall(function()
            local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
            local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
            local d = sc:call("findGameObject(System.String)", "GUIDifficulty")
            local diff = d ~= nil and d:call("get_DrawSelf") == true
            local sl = m:call("get_scrollList")
            local scroll = sl:call("get_ScrollIndex")
            return coop8_gamemenu_state("main") .. " " .. tostring(sl:call("get_SelectedIndex")) ..
                (scroll ~= 0 and (" SCROLLED" .. tostring(scroll)) or "") .. (diff and " DIFFICULTY" or "")
        end)
        local key = ok and s or ("err " .. tostring(s))
        if key ~= TCR.last then TCR.last = key TCR.log[#TCR.log + 1] = key end
    end)
end
return "watching"
"""
READ = 'TCR.on = false return table.concat(TCR.log, " > ")'
# the list: each entry's menu type, the Co-op line's index, the game's state
INFO = """
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local l = m:get_field("selectMenuList")
local t = {}
for i = 0, l:call("get_Count") - 1 do t[#t + 1] = tostring(m:call("getMenuType", i)) end
local S = coop8_gamemenu_data.main
return table.concat(t, ",") .. "|" .. tostring(S.coop_index) .. "|" .. coop8_gamemenu_state("main") .. "|" ..
    tostring(m:call("get_scrollList"):call("get_SelectedIndex"))
"""
TEST_PAGE = """
TCRP = { ran = nil, register = TCRP and TCRP.register or coop8_gamemenu_register }
local n = %d
TCRP.register("main", function()
    local lines = {}
    for i = 1, n - 1 do lines[#lines + 1] = { label = "Line " .. i, hint = "", run = function() TCRP.ran = i end } end
    lines[#lines + 1] = { label = "Back", hint = "", run = function() coop8_gamemenu_back("main") end }
    return { title = "Test", lines = lines }
end)
coop8_gamemenu_register = function() end      -- the lobby's own page waits while this runs
return "test page with " .. n .. " lines"
"""
RESTORE = 'if TCRP and TCRP.register then coop8_gamemenu_register = TCRP.register end TCRP = nil return "restored"'
# a page whose second line opens a child page: L1 L2 L3 Back / C1 C2 Back
PARENT_PAGE = """
TCRP = { ran = nil, register = TCRP and TCRP.register or coop8_gamemenu_register }
local function child()
    return { title = "Child", lines = { { label = "C1", hint = "", run = function() TCRP.ran = 11 end },
        { label = "C2", hint = "", run = function() TCRP.ran = 12 end },
        { label = "Back", hint = "", run = function() coop8_gamemenu_back("main") end } } }
end
TCRP.register("main", function()
    return { title = "Parent", lines = { { label = "L1", hint = "", run = function() TCRP.ran = 1 end },
        { label = "L2", hint = "", run = function() coop8_gamemenu_open("main", child()) end },
        { label = "L3", hint = "", run = function() TCRP.ran = 3 end },
        { label = "Back", hint = "", run = function() coop8_gamemenu_back("main") end } } }
end)
coop8_gamemenu_register = function() end
return "parent and child pages"
"""
GUIS = """
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = sc:call("findComponents(System.Type)", sdk.typeof("via.gui.GUI"))
local ok, els = pcall(function() return arr:get_elements() end)
if not ok then return "?" end
local out = {}
for _, g in ipairs(els) do
    local go = g:call("get_GameObject")
    if go and go:call("get_DrawSelf") and g:call("get_Enabled") then out[#out + 1] = go:call("get_Name") end
end
table.sort(out)
return table.concat(out, ",")
"""
DRAWN = """
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local mm = sc:call("findGameObject(System.String)", "GUIMainMenu")
local ti = sc:call("findGameObject(System.String)", "GUITitle")
if ti and ti:call("get_DrawSelf") then return "title" end
return (mm and mm:call("get_DrawSelf")) and "menu" or "neither"
"""


def row_y(i):
    return str(round(ROW_Y0 + ROW_DY * i, 3))


def info(c):
    ok, r = v8bots.lua(c, INFO, 15)
    types, coop, st, sel = (str(r).strip().split("|") + ["?"] * 4)[:4]
    return [int(x) for x in types.split(",") if x.isdigit()], int(coop) if coop.isdigit() else -1, st, sel


def run_seq(c, steps):
    v8bots.lua(c, WATCH, 15)
    botkeys.send(c, "seq", steps)
    time.sleep(1.0)
    ok, r = v8bots.lua(c, READ, 15)
    return str(r).strip()


def settled(log):
    """the sequence ended unscrolled (the rows show the entries they are labelled for) and without the difficulty
    screen"""
    last = log.split(" > ")[-1]
    return "SCROLLED" not in last and "DIFFICULTY" not in log


def recover(c, log):
    if "DIFFICULTY" in log:
        botkeys.send(c, "rclick", ["0.5", "0.3"])      # the difficulty screen's Back
        time.sleep(2.0)
    types, coop, st, sel = info(c)
    if st == "page":
        v8bots.lua(c, 'for _ = 1, 6 do coop8_gamemenu_back("main") end return 1', 15)
        time.sleep(1.0)


def main(c):
    rows = []

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    types, coop, st, sel = info(c)
    if st != "game" or coop < 0:
        print(f"not at the game's list with a Co-op line: state={st} coop={coop}")
        return 2
    y = row_y(coop)

    # TCR5: under Continue (or first without one), the game's own lines in their order
    game_types = [t for i, t in enumerate(types) if i != coop]
    want = game_types.index(CONTINUE) + 1 if CONTINUE in game_types else 0
    check("TCR5 the Co-op line right under Continue", coop == want and types[coop] == OPTIONS,
          f"Co-op at row {coop + 1}, wanted row {want + 1}; list {types}")

    # TCR6: hovering each line (real moves) puts the cursor on it, the Co-op line and Options included
    bad = []
    for i in range(len(types)):
        botkeys.send(c, "hover", ["0.501", row_y(i)])
        s = info(c)[3]
        if s != str(i):
            bad.append(f"row {i + 1} -> cursor {s}")
    check("TCR6 hovering each line selects it", not bad, ", ".join(bad) or f"all {len(types)} rows")

    # TCR1: click Co-op, Esc, click again without moving
    log = run_seq(c, [f"click:0.501:{y}", "wait:1.5", "esc", "wait:1.5", "clickhere", "wait:1.5"])
    ok = log.split(" > ")[-1].startswith("page") and settled(log) and " > game" in log
    check("TCR1 click Co-op, Esc, click again without moving: the page again", ok, log)
    recover(c, log)

    # TCR2: a test page whose Back line sits on the Co-op line's row: click Co-op, click Back without moving, again
    print(v8bots.lua(c, TEST_PAGE % (coop + 1), 15))
    log = run_seq(c, [f"click:0.501:{y}", "wait:1.5", "clickhere", "wait:1.5", "clickhere", "wait:1.5"])
    ok_r, ran = v8bots.lua(c, "return tostring(TCRP and TCRP.ran)", 10)
    states = [s.split(" ")[0] for s in log.split(" > ")]
    ok = (states[-1] == "page" and "game" in states[states.index("page"):] and settled(log)
          and str(ran).strip() == "nil")
    check("TCR2 click Back without moving, then Co-op without moving: the list, then the page", ok,
          log + f" (a test line ran: {str(ran).strip()})")
    recover(c, log)
    print(v8bots.lua(c, RESTORE, 10))

    # TCR3: keyboard only (pointer parked off the list): Enter on Co-op, Esc, Enter
    v8bots.lua(c, "local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), "
                  "'get_CurrentScene') local m = sc:call('findGameObject(System.String)', 'GUIMainMenu'):call('getComponent(System.Type)', "
                  "sdk.typeof('app.GUIMainMenu')) m:call('get_scrollList'):call('setSelectedIndex(System.Int32, System.Boolean)', %d, true) "
                  "return 1" % coop, 10)
    log = run_seq(c, ["hover:0.08:0.08", "wait:0.5", "enter", "wait:1.5", "esc", "wait:1.5", "enter", "wait:1.5"])
    after_esc = [s for s in log.split(" > ") if s.startswith("game")]
    ok = (log.split(" > ")[-1].startswith("page") and settled(log)
          and any(s == f"game {coop}" for s in after_esc))
    check("TCR3 keyboard: Esc puts the cursor on Co-op, Enter opens the page again", ok, log)
    recover(c, log)

    # TCR4: a right click on a page: back to the game's list
    log = run_seq(c, [f"click:0.501:{y}", "wait:1.5", "rclick:0.5:0.3", "wait:1.5"])
    _, drawn = v8bots.lua(c, DRAWN, 10)                 # still the main menu (the game took no Back of its own)
    ok = (log.split(" > ")[-1].startswith("game") and "page" in log and settled(log)
          and str(drawn).strip() == "menu")
    check("TCR4 a right click on a page: the game's list", ok, log + f" ({str(drawn).strip()})")
    recover(c, log)

    # TCR7: parent page, its L2 opens a child; on the child the pointer on row 1 (C1), right click there, then a click
    # without moving: the parent's line under the pointer (L1) runs, not L2 (the line the child came from)
    print(v8bots.lua(c, PARENT_PAGE, 15))
    log = run_seq(c, [f"click:0.501:{y}", "wait:1.5", f"click:0.501:{row_y(1)}", "wait:1.5", f"rclick:0.501:{row_y(0)}",
                      "wait:1.5", "clickhere", "wait:1.5"])
    ok_r, ran = v8bots.lua(c, "return tostring(TCRP and TCRP.ran)", 10)
    ok = str(ran).strip() == "1" and settled(log)
    check("TCR7 right click on a child page, then a click without moving: the line under the pointer", ok,
          log + f" (ran {str(ran).strip()}, wanted 1)")
    recover(c, log)
    print(v8bots.lua(c, RESTORE, 10))

    # TCR8: the game's own Options line (under Co-op): its own menu opens, not the co-op page; closed again after
    before = set(str(v8bots.lua(c, GUIS, 15)[1]).split(","))
    log = run_seq(c, [f"click:0.501:{row_y(coop + 1)}", "wait:2.0"])
    after = set(str(v8bots.lua(c, GUIS, 15)[1]).split(","))
    opened = sorted(after - before)
    ok = "page" not in log and settled(log) and len(opened) > 0
    check("TCR8 a click on Options opens the game's Options, not Co-op", ok, log + f" (new screens: {opened})")
    for k in (["rclick", "0.5", "0.3"], ["esc"], ["back"]):          # close it: right click, else Esc, else Backspace
        if set(str(v8bots.lua(c, GUIS, 15)[1]).split(",")) <= before:
            break
        botkeys.send(c, k[0], k[1:])
        time.sleep(2.0)
    _, drawn = v8bots.lua(c, DRAWN, 10)
    print("after TCR8:", str(drawn).strip(), str(v8bots.lua(c, GUIS, 15)[1]))

    print(f"TCR {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
