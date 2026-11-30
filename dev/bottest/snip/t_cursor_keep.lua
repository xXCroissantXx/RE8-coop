-- t_cursor_keep.lua (bot test, review 2026-11-29): when a main-menu page's lines change under the cursor, the cursor
-- stays on its line by label, else goes to a note (a line that does nothing), else to the last line, never to whatever
-- line took its row number. Bot at the main menu's own list. Test pages only (nothing joined, nothing sent). Answers
-- "running", then TCK.result:
--   a line put in above the cursor: the cursor moves down with its line
--   the same number of lines, all new (Joining..., Cancel -> Session with..., Leave session): the cursor on the note,
--     not on Leave session
--   Back by a key to the page a page came from: the cursor on the line it was opened from, found by label after lines
--     were added above it
local function menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
local m = menu()
if not m then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
if coop8_gamemenu_state("main") ~= "game" then return "FAIL: not at the main menu's own list" end
local sl = m:call("get_scrollList")
local function sel() return sl:call("get_SelectedIndex") end
local function cursor(i) sl:call("setCursorIndex(System.Int32, System.Boolean)", i, false) sl:call("setSelectedIndex(System.Int32, System.Boolean)", i, false) end
local function line(label, isnote) return { label = label, hint = "", note = isnote or nil, run = function() end } end
TCK = { result = nil, bad = {}, lines = {}, t0 = os.clock(), phase = 1 }
local page = { title = "K", build = function() return TCK.lines end }
TCK.lines = { line("A"), line("B"), line("C"), line("Back") }
coop8_gamemenu_open("main", page)
cursor(2)                                            -- on "C"
TCK.lines = { line("New"), line("A"), line("B"), line("C"), line("Back") }
coop8_gamemenu_refresh("main")
if sel() ~= 3 then TCK.bad[#TCK.bad + 1] = "a line above: cursor " .. tostring(sel()) .. ", wanted 3 (C)" end
-- same count, all new lines
TCK.lines = { line("Joining the session...", true), line("Cancel"), line("Back") }
coop8_gamemenu_refresh("main")
cursor(1)                                            -- on "Cancel"
TCK.lines = { line("Session with Pal", true), line("Leave session"), line("Back") }
coop8_gamemenu_refresh("main")
if sel() ~= 0 then TCK.bad[#TCK.bad + 1] = "Cancel -> Leave session: cursor " .. tostring(sel()) .. ", wanted 0 (the note)" end
-- Back by a key: to the line the child page came from, by label
TCK.lines = { line("X"), line("Y"), line("Z"), line("Back") }
coop8_gamemenu_refresh("main")
cursor(1)                                            -- on "Y"
coop8_gamemenu_open("main", { title = "Child", lines = { line("C1"), line("Back") } })
TCK.lines = { line("Note", true), line("W"), line("X"), line("Y"), line("Z"), line("Back") }
coop8_gamemenu_back("main")                          -- (no click: a key's Back)
if sel() ~= 3 then TCK.bad[#TCK.bad + 1] = "back to the parent: cursor " .. tostring(sel()) .. ", wanted 3 (Y)" end
for _ = 1, 4 do coop8_gamemenu_back("main") end
TCK.result = #TCK.bad == 0 and "PASS" or ("FAIL: " .. table.concat(TCK.bad, "; "))
return TCK.result
