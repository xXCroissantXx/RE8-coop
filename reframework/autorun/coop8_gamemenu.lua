-- coop8_gamemenu.lua: village-coop's "Co-op" line in the game's own main menu, and the co-op pages shown in that
-- same list: the game's font, cursor, sounds, mouse, keyboard and pad. Facts: SYNC_STATUS.md, "Game menus".
--
-- How: the main menu's list (app.GUIMainMenu.selectMenuList) gets one more entry right under Continue (the first line
-- without a save), the game's own Options item again, so the game's input handling (a click, Enter, the pad's confirm)
-- calls onOption for that line. A pre-hook on the menu's handlers turns a decision on the Co-op line into opening the
-- co-op page and skips the game's handling (void methods only). A page shows its lines in the same rows (the list's
-- count set to the page's, the rows' texts written); a decision on a row reaches the handler of the list entry at that
-- index, which the hooks turn into running the page's line. A page longer than the list gets more Options entries at
-- the end. The game's own entries are never taken out or reordered; only the ones added here are taken off again (the
-- page's from the end, and only if they are still there), and no game object is kept between frames (addresses only).
-- Back (a page's last line, Esc / Backspace / the pad's B, or a right click as on the game's own sub-screens) shows the
-- previous page, then the game's own list. Every hook does nothing on an error: the menu then works as it does without
-- the mod.
-- The mouse: the game moves its cursor to the row under the pointer only when the mouse moves, and a click takes the
-- cursor's row. So when a click opens or closes a page, the cursor stays on the clicked row (the one under the still
-- pointer); after a key or the pad it goes to the page's first line, back to the line a page was opened from, or to
-- the Co-op line (owner 2026-11-29: a page that reset the cursor under a still pointer had the next click on Co-op
-- start New Game, every time).
--
-- For the other scripts:
--   coop8_gamemenu_register("main", fn)   fn() returns the page the Co-op line opens
--   a page: { title = "...", lines = { { label = string|fn, value = nil|string|fn, hint = string|fn, run = fn(now) },
--             ... }, on_show = fn(), build = fn() }   (label / value / hint functions are read again twice a second;
--             build, if there, gives the lines afresh then: pages that change with a session's state)
--   coop8_gamemenu_open(menu, page), coop8_gamemenu_back(menu), coop8_gamemenu_refresh(menu),
--   coop8_gamemenu_state(menu) -> "game" | "page", coop8_gamemenu_top(menu) -> the page shown, coop8_gamemenu_lines_max(menu),
--   coop8_gamemenu_call(menu, method)     runs one of the menu's own handlers (onContinue...) from a page
-- The main menu only: the pause menu's Co-op line is coop8_pausemenu.lua (2026-11-30); coop8_gamemenu_pause_ok() says
-- false (F9 / L3 + R3 and coop8_menu.lua stay as they are).

local GEN = (coop8_gamemenu_gen or 0) + 1
coop8_gamemenu_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_gamemenu] " .. tostring(msg)) end end

local LINE = "Co-op"
local HINT = "Play together: host or find a session, invite a friend, start together."
local MAX_LINES = 7                    -- rows a page uses (the list's own seven; it isn't scrolled past them)
local HANDLERS = { "onNewGame", "onLoadGame", "onContinue", "onOption", "onBonusMenu", "onStore", "onCampaignStore" }
-- the starts: coop8_gamemenu_start_gate(name) (set by coop8_lobby.lua) may return a page to show instead
local START_HANDLERS = { onNewGame = true, onLoadGame = true, onContinue = true }
local OPTION_TYPE = 1066986038          -- GUIMainMenu.getMenuType of the Options entry (read in bot B, 2026-11-29)
local CONTINUE_TYPE = 3262971958        -- ... and of Continue
local MOUSE_L, MOUSE_R = 1, 2           -- via.hid.MouseButton
local GUARD = 0.3                       -- s after a page opens or closes: a click then is a double click's second, not
                                        -- a choice on the new rows (review 2026-11-29: it could cancel a join)

coop8_gamemenu_data = coop8_gamemenu_data or { main = {} }
local S = coop8_gamemenu_data.main
-- Kept across a reload: S.added = { count, item, index } (the list with our Co-op entry: its length, the entry's
-- address and place), S.extra (entries added for a page, at the end) and S.page_item (their address). A reload while a
-- page showed takes those off first and gives the game its list back (S.repair); a reload over v0.4's line (at the
-- end, no index) moves it (S.upgrade).
S.extra = S.extra or 0
S.repair = S.extra > 0 or (S.pages ~= nil and #S.pages > 0)     -- (a page's rows left: the game's list again)
S.upgrade = S.added ~= nil and S.added.index == nil
S.pages, S.pending, S.bypass, S.act = {}, nil, false, nil
S.coop_index = S.added and S.added.index or nil     -- (a reload at the main menu keeps the line working)

local function current_scene()
    return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
end
-- The menu by its GameObject's name (no component search: that answered with an unusable array now and then).
local function main_menu()
    local sc = safe(current_scene)
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIMainMenu")
    return go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.GUIMainMenu")) or nil
end
local function addr(o) return o and safe(o.get_address, o) end
local function row_text(item)
    local c = safe(item.call, item, "get_Child")
    while c do
        if safe(c.call, c, "get_Name") == "m_name" then return c end
        c = safe(c.call, c, "get_Next")
    end
    return nil
end
local function rows_of(m)
    local sl = safe(m.call, m, "get_scrollList")
    local items = sl and safe(function() return coop8_elements(sl:call("get_Items")) end) or {}
    return sl, items
end
local function list_of(m) return safe(m.get_field, m, "selectMenuList") end
local function count_of(l) return l and safe(l.call, l, "get_Count") or 0 end
local function selected(m)
    local sl = safe(m.call, m, "get_scrollList")
    return sl and safe(sl.call, sl, "get_SelectedIndex")
end
-- The cursor on row i with the list unscrolled. The list (Loop on) keeps SelectedIndex = ScrollIndex + CursorIndex, so
-- setSelectedIndex alone scrolls it: the entries drawn rotated under the labels this script writes by row (owner
-- 2026-11-29: "Options, Options, Bonuses, Co-op, New Game...", a click on "Co-op" took Online Store's entry and a page's
-- line its neighbour's). The cursor's row first, then the selection, leaves ScrollIndex 0 (bot B).
-- The list's rows on screen (its row controls: 8 in the main menu, bot B); a list longer than that has to scroll, and
-- the game's own scrolling is then left alone (a game list of more lines than the owner's 6, an edition with more
-- content say: not seen yet, review 2026-11-29).
local function rows_count(sl)
    local ok, n = pcall(function() return #coop8_elements(sl:call("get_Items")) end)
    return ok and n or 0
end
local function all_in_view(sl)
    local n, rows = safe(sl.call, sl, "get_ItemCount") or 0, rows_count(sl)
    return rows > 0 and n <= rows
end
-- The list's two counts, both the lines shown. ItemCount is its rows in use; ItemMax is how many entries its own
-- next() / prev() (the mouse wheel) count round. Left at the game's 7 under a page of 5, the wheel on the page's last
-- line went on to "entry 5": the rows slid up one (the first line gone, a row with the game's "Online Store" in view)
-- and stayed there, ScrollIndex put back or not (owner 2026-12-21: "If I scroll down I see online store option pop up
-- and I cant scroll back up to start the game"; bot B: next() on the last row, every row 50 higher, for good; with
-- ItemMax the page's own count next() lands on the first line and prev() on the last, no row moved).
local function set_counts(sl, n)
    if (safe(sl.call, sl, "get_ItemMax") or 0) < n then sl:call("set_ItemMax", n) end       -- (never fewer than in use)
    sl:call("set_ItemCount", n)
    if safe(sl.call, sl, "get_ItemMax") ~= n then sl:call("set_ItemMax", n) end
end
local function put_cursor(sl, i)
    if not all_in_view(sl) then pcall(sl.call, sl, "setSelectedIndex(System.Int32, System.Boolean)", i, false) return end
    pcall(sl.call, sl, "setCursorIndex(System.Int32, System.Boolean)", i, false)
    pcall(sl.call, sl, "setSelectedIndex(System.Int32, System.Boolean)", i, false)
end
-- every row in view: a list scrolled any other way (a key's wrap...) is put back, its selection kept; true when it was
local function unscroll(m)
    local sl = safe(m.call, m, "get_scrollList")
    local s = sl and safe(sl.call, sl, "get_ScrollIndex")
    if s == nil or s == 0 or not all_in_view(sl) then return false end
    local sel = safe(sl.call, sl, "get_SelectedIndex")
    if not sel then return false end
    put_cursor(sl, sel)
    log("the list was scrolled by " .. tostring(s) .. ": put back")
    return true
end
-- the row on screen showing list entry i (the list scrolled: entry i sits ScrollIndex rows higher), nil when out of view
local function row_of_entry(sl, i)
    local n = safe(sl.call, sl, "get_ItemCount") or 0
    local s = safe(sl.call, sl, "get_ScrollIndex") or 0
    if n <= 0 then return nil end
    local r = (i - s) % n
    return r < rows_count(sl) and r or nil
end
local function eval(v, ...) if type(v) == "function" then return v(...) end return v end
local function line_text(line)
    local ok, label, v2 = pcall(eval, line.label)
    local value = line.value ~= nil and eval(line.value) or v2
    label = ok and tostring(label or "") or "?"
    if value ~= nil and value ~= "" then return label .. ": " .. tostring(value) end
    return label
end
-- A line by its label (not its row number): what the cursor stays on when a page's lines change under it. Kept by
-- row number, a cursor left on Search sessions found Cancel, then Leave session, under it as a session started, and one
-- on Back found the third session when results came in (review 2026-11-29).
local function line_key(line)
    local ok, label = pcall(eval, line and line.label)
    return ok and tostring(label or "") or ""
end
-- the row of the line with that label in lines, else of the first note (a line that does nothing), else the last line
-- (Back on the co-op pages)
local function same_line(lines, key)
    if key then for i, line in ipairs(lines) do if line_key(line) == key then return i - 1 end end end
    for i, line in ipairs(lines) do if line.note then return i - 1 end end
    return math.max(0, #lines - 1)
end
-- The game's Options entry: its handler only opens a menu, the safest one to borrow. Else the 4th entry, else the last.
local function options_item(m, l)
    local n = count_of(l)
    for i = 0, n - 1 do
        if safe(m.call, m, "getMenuType", i) == OPTION_TYPE then return safe(l.call, l, "get_Item", i) end
    end
    return safe(l.call, l, "get_Item", n >= 4 and 3 or n - 1)
end
local function last_is(l, a) local n = count_of(l) return n > 0 and addr(safe(l.call, l, "get_Item", n - 1)) == a end

-- Help line (the GUIGuide GUI's description text).
local function guide_text()
    local sc = safe(current_scene)
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIGuide")
    local gui = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.gui.GUI"))
    local c = gui and safe(gui.call, gui, "get_View")
    for _, name in ipairs({ "main", "c_guide", "description", "m_text" }) do
        local k = c and safe(c.call, c, "get_Child")
        while k and safe(k.call, k, "get_Name") ~= name do k = safe(k.call, k, "get_Next") end
        c = k
    end
    return c
end
local function show_hint(text)
    local t = text and guide_text()
    if t and safe(t.call, t, "get_Message") ~= text then pcall(t.call, t, "set_Message", text) end
end

-- The mouse --------------------------------------------------------------------------------------------------------
-- The game's mouse buttons this frame: held, pressed or released (via.hid.MouseButton flags).
local mouse_td = sdk.find_type_definition("via.hid.Mouse")
local function mouse_buttons()
    if coop8_split_keys and not coop8_split_keys() then return 0 end
    local ms = safe(sdk.get_native_singleton, "via.hid.Mouse")
    local dev = ms and mouse_td and safe(sdk.call_native_func, ms, mouse_td, "get_MergedDevice")
    if not dev then return 0 end
    local b = 0
    for _, g in ipairs({ "get_Button", "get_ButtonDown", "get_ButtonUp" }) do
        b = b | math.floor(tonumber(safe(dev.call, dev, g)) or 0)
    end
    return b
end
-- The cursor when rows change under the pointer (see the top): after a click (S.act.mouse) the clicked row, else
-- `other` (a page's first line, the line a page was opened from, the Co-op line); within the n rows.
local function cursor_for(n, other)
    local a = S.act
    local at = (a and a.mouse and a.row) or other or 0
    return math.max(0, math.min(at, n - 1))
end

-- The Co-op line ------------------------------------------------------------------------------------------------
-- ours there: the Options item at our place, and the list holding it twice (Options itself sits right under Continue
-- too: a list of the game's own one entry longer would otherwise pass, review 2026-11-29)
local function coop_present(l)
    if not (S.added ~= nil and S.added.index ~= nil and count_of(l) == S.added.count
            and addr(safe(l.call, l, "get_Item", S.added.index)) == S.added.item) then return false end
    local twice = 0
    for i = 0, count_of(l) - 1 do
        if addr(safe(l.call, l, "get_Item", i)) == S.added.item then twice = twice + 1 end
    end
    return twice >= 2
end
-- Its place: right under Continue (owner 2026-11-29), the first line without a save (no Continue).
local function coop_slot(m, l)
    for i = 0, count_of(l) - 1 do
        if safe(m.call, m, "getMenuType", i) == CONTINUE_TYPE then return i + 1 end
    end
    return 0
end
-- Ours from an earlier copy of this script whose state is gone (REFramework's "Reset scripts": review 2026-11-30, the
-- next copy put a second entry in, and the first showed as another "Options"): the Options item right where ours
-- goes, and again further down. Kept instead of put in twice; Options items after the game's last line (a page's
-- extra rows) taken off.
local function adopt_entry(m, l)
    local at = coop_slot(m, l)
    local it = safe(l.call, l, "get_Item", at)
    if not it or safe(m.call, m, "getMenuType", at) ~= OPTION_TYPE then return false end
    local a = addr(it)
    local function count_a()
        local n = 0
        for i = 0, count_of(l) - 1 do if addr(safe(l.call, l, "get_Item", i)) == a then n = n + 1 end end
        return n
    end
    if count_a() < 2 then return false end
    while count_a() > 2 and last_is(l, a) do l:call("RemoveAt", count_of(l) - 1) end
    S.added = { count = count_of(l), item = a, index = at }
    log("Co-op line found from before (line " .. (at + 1) .. "): kept")
    return true
end
-- Before the game builds the rows: our entry in its list, and a row for it.
local function ensure_entry(m)
    if #S.pages > 0 or S.repair then return end
    local l = list_of(m)
    if not l then return end
    if not coop_present(l) and not (S.added == nil and adopt_entry(m, l)) then
        if S.added and not S.added.index and count_of(l) == S.added.count and last_is(l, S.added.item) then
            l:call("RemoveAt", count_of(l) - 1)                -- (a reload over v0.4's line, at the end)
        end
        local item = options_item(m, l)
        if not item then return end
        local at = coop_slot(m, l)
        l:call("Insert", at, item)
        S.added = { count = count_of(l), item = addr(item), index = at }
        S.hot_until = os.clock() + 0.6
        log("Co-op line added (line " .. (at + 1) .. " of " .. S.added.count .. ")")
    end
    S.coop_index = S.added.index
    local sl = safe(m.call, m, "get_scrollList")
    if sl and (safe(sl.call, sl, "get_ItemMax") or 0) < S.added.count then sl:call("set_ItemMax", S.added.count) end
    if sl and safe(sl.call, sl, "get_ItemCount") ~= S.added.count then sl:call("set_ItemCount", S.added.count) end
end
-- Its mouse click zone. The game's mouse (GUIMainMenu.mouseHitController) gets its zones from setupScrollList (which
-- the game also runs on every cursor move): one register(key, ...) per row, the key the row's menu type, a later row
-- with the same key replacing the earlier one. So the Co-op line (Options' type again) left one of the two rows without
-- a zone, and a click there did nothing (owner 2026-11-29: Co-op under Continue took no clicks; bot B, t_coop_reopen
-- TCR1). The register pre-hook below gives the second row registered under a key already used in that setup a key of
-- our own, inside the game's own setup: every row keeps a zone, and a click takes the line under the pointer (the zone
-- only makes the row clickable; the row's entry decides: onOption, as Enter). By key, not by row: the setup can run on
-- a list scrolled for a moment, or inside another setup. (Zones added by hand from outside crashed bot B twice,
-- c0000005, 2026-11-29: the game sets them up again on every cursor move.)
local COOP_KEY = 3221225985             -- (no menu type)
-- After: the line reads "Co-op".
local function label_line(m)
    if #S.pages > 0 or not S.coop_index then return end
    local sl, items = rows_of(m)
    local r = sl and row_of_entry(sl, S.coop_index)                -- (the row showing our entry: see row_of_entry)
    local item = r and items[r + 1]
    local t = item and row_text(item)
    if t and safe(t.call, t, "get_Message") ~= LINE then t:call("set_Message", LINE) end
    if item and safe(item.call, item, "get_Visible") ~= true then pcall(item.call, item, "set_Visible", true) end
    if selected(m) == S.coop_index then show_hint(HINT) end
end

-- Pages ---------------------------------------------------------------------------------------------------------
local function top() return S.pages[#S.pages] end
local function rebuild(p)
    if p and p.build then
        local ok, lines = pcall(p.build)
        if ok and type(lines) == "table" then p.lines = lines else log("page build error: " .. tostring(lines)) end
    end
end
local function page_lines(p)
    local out = {}
    for i, line in ipairs(p and p.lines or {}) do if i <= MAX_LINES then out[#out + 1] = line end end
    return out
end
-- enough list entries for the page's rows: Options entries added at the end
local function grow_list(m, n)
    local l = list_of(m)
    if not l then return false end
    while count_of(l) < n do
        local item = options_item(m, l)
        if not item then return false end
        l:call("Add", item)
        S.page_item = addr(item)
        S.extra = S.extra + 1
    end
    return true
end
-- the entries added for pages off again (from the end, while they are still ours)
local function shrink_list(m)
    local l = list_of(m)
    while l and S.extra > 0 and S.page_item and last_is(l, S.page_item) do
        l:call("RemoveAt", count_of(l) - 1)
        S.extra = S.extra - 1
    end
    S.extra = 0
end
local function write_texts(m)
    local p = top()
    if not p or not p.texts then return end
    local _, items = rows_of(m)
    for i, want in ipairs(p.texts) do
        local t = items[i] and row_text(items[i])
        if S.look then want = string.upper(want) end          -- (the lobby's column: capitals, as its header)
        if t and safe(t.call, t, "get_Message") ~= want then pcall(t.call, t, "set_Message", want) end
    end
end
local function keep_hint(m)
    local p = top()
    local sel = selected(m)
    local line = p and sel and page_lines(p)[sel + 1]
    if line then show_hint(eval(line.hint) or "") end
end
-- start: the cursor's row for a page shown afresh (cursor_for); keep_cursor: the same page drawn again (its lines
-- changed) keeps the cursor on the same line by its label (same_line; final review 2026-11-29: results coming in moved
-- it onto the first session just as Enter was pressed on Back)
local function render(m, keep_cursor, start)
    local p = top()
    if not p then return end
    local lines = page_lines(p)
    local key = keep_cursor and p.keys and p.keys[(selected(m) or 0) + 1] or nil
    p.texts, p.keys = {}, {}
    for i, line in ipairs(lines) do p.texts[i] = line_text(line) p.keys[i] = line_key(line) end
    if not grow_list(m, #lines) then error("no list") end
    local sl = safe(m.call, m, "get_scrollList")
    if not sl then error("no scroll list") end
    set_counts(sl, #lines)
    local at = 0
    if #lines > 0 then at = keep_cursor and same_line(lines, key) or cursor_for(#lines, start) end
    put_cursor(sl, at)
    write_texts(m)
    S.texts_t = os.clock()
end
-- place: put the cursor back (leaving the pages): on the clicked row after a click, else on the Co-op line
local function game_list(m, place)
    S.repair = false
    S.hot_until = os.clock() + 0.6
    shrink_list(m)
    local l = list_of(m)
    local sl = safe(m.call, m, "get_scrollList")
    if sl and l then set_counts(sl, count_of(l)) end
    pcall(m.call, m, "setupScrollList")                 -- the game's own texts; our pre-hook keeps the Co-op line
    local n = sl and safe(sl.call, sl, "get_ItemCount") or 0
    if place and S.coop_index and n > 0 then
        local at = cursor_for(n, S.coop_index)
        -- clicked below the game's own lines (a page longer than its list: no save, review 2026-11-29): no line under
        -- the pointer there, so the Co-op line, not the game's last one
        if S.act and S.act.mouse and S.act.row and S.act.row >= n then at = S.coop_index end
        put_cursor(sl, at)
        -- the help line: the game writes a line's own a frame after its cursor moves, not when it lands where the
        -- page's was; no page's words left there (the Co-op line's own is written by label_line)
        if at ~= S.coop_index then show_hint("") end
    end
end

function coop8_gamemenu_register(menu, fn) if coop8_gamemenu_gen == GEN and menu == "main" then S.root = fn end end
function coop8_gamemenu_state(menu) return (menu == "main" and #S.pages > 0) and "page" or "game" end
function coop8_gamemenu_top(menu) return menu == "main" and top() or nil end
function coop8_gamemenu_lines_max(menu) return menu == "main" and MAX_LINES or 0 end
function coop8_gamemenu_pause_ok() return false end
function coop8_gamemenu_open(menu, page)
    if coop8_gamemenu_gen ~= GEN or menu ~= "main" or type(page) ~= "table" then return false end
    local m = main_menu()
    if not m then return false end
    local from = top()
    if from then                                        -- Back by a key returns to the line this page came from
        from.cursor_key = from.keys and from.keys[(selected(m) or 0) + 1] or nil
    end
    S.pages[#S.pages + 1] = page
    S.guard_t = os.clock() + GUARD
    if page.on_show then pcall(page.on_show) end
    rebuild(page)
    local ok, err = pcall(render, m, false, 0)
    if not ok then
        log("page error: " .. tostring(err))
        S.pages = {}
        pcall(game_list, m)
        return false
    end
    return true
end
-- does the page shown wait for an answer (split screen: then its player has to see it)
function coop8_gamemenu_asks(menu)
    local p = menu == "main" and coop8_gamemenu_gen == GEN and top() or nil
    return p ~= nil and p.asks == true
end
function coop8_gamemenu_back(menu)
    if coop8_gamemenu_gen ~= GEN or menu ~= "main" or #S.pages == 0 then return false end
    table.remove(S.pages)
    S.guard_t = os.clock() + GUARD
    local m = main_menu()
    if not m then S.pages = {} S.repair = S.extra > 0 return false end
    if #S.pages > 0 then
        local p = top()
        if p.on_show then pcall(p.on_show) end
        rebuild(p)
        local ok, err = pcall(render, m, false, same_line(page_lines(p), p.cursor_key))
        if not ok then log("page error: " .. tostring(err)) S.pages = {} pcall(game_list, m, true) end
    else
        pcall(game_list, m, true)
    end
    return true
end
function coop8_gamemenu_refresh(menu)
    if coop8_gamemenu_gen ~= GEN or menu ~= "main" or #S.pages == 0 then return end
    local p = top()
    local before = #page_lines(p)
    rebuild(p)
    local lines = page_lines(p)
    local m = main_menu()
    if not m then return end
    if #lines ~= before or #lines ~= (p.texts and #p.texts or -1) then pcall(render, m, true) return end
    -- the same number of lines, another one under the cursor (Joining..., Cancel -> Session with..., Leave session):
    -- drawn again, the cursor on its line by label (see same_line)
    local sel = selected(m)
    if sel and p.keys and p.keys[sel + 1] ~= line_key(lines[sel + 1]) then pcall(render, m, true) return end
    for i, line in ipairs(lines) do p.texts[i] = line_text(line) p.keys[i] = line_key(line) end
    write_texts(m)
end
-- Run one of the menu's own handlers ("onContinue", "onLoadGame", "onNewGame") for a page's Start line: the game's
-- list comes back first, and the decision hooks let this call through.
function coop8_gamemenu_call(menu, method)
    if coop8_gamemenu_gen ~= GEN or menu ~= "main" then return false end
    local m = main_menu()
    if not m then return false end
    if #S.pages > 0 then S.pages = {} pcall(game_list, m) end
    S.bypass = true
    local ok, err = pcall(m.call, m, method)
    S.bypass = false
    if not ok then log(method .. " failed: " .. tostring(err)) end
    return ok
end

-- Hooks ---------------------------------------------------------------------------------------------------------
local mm_td = sdk.find_type_definition("app.GUIMainMenu")
local function hook(name, pre, post)
    local mt = mm_td and mm_td:get_method(name)
    if not mt then log("no method " .. name) return end
    sdk.hook(mt, pre, post)
end
hook("setupScrollList", function(args)
    if coop8_gamemenu_gen ~= GEN then return end
    -- this setup's click zones (see COOP_KEY): the main menu's controller and the keys registered so far; a setup run
    -- inside another gets its own and gives the outer one back after (review 2026-11-29: an emptied one made the
    -- outer setup's other rows count as repeats)
    S.reg_stack = S.reg_stack or {}
    if #S.reg_stack > 8 then S.reg_stack = {} end      -- (a post-hook never run: nothing kept for long)
    S.reg_stack[#S.reg_stack + 1] = S.reg or false
    S.reg = nil
    pcall(function()
        local m = sdk.to_managed_object(args[2])
        ensure_entry(m)
        local h = safe(m.call, m, "get_mouseHitController")
        S.reg = h and { t = os.clock(), hit = addr(h), seen = {}, dups = 0 } or nil
    end)
end, function(ret)
    if coop8_gamemenu_gen ~= GEN then return ret end
    S.reg = S.reg_stack and table.remove(S.reg_stack) or nil
    if S.reg == false then S.reg = nil end
    pcall(function()
        local m = main_menu()
        if m and #S.pages == 0 then label_line(m) end
    end)
    return ret
end)
-- Every row its own click zone (see COOP_KEY): in the main menu's setup, a key already used in that setup is replaced.
local mhc_td = sdk.find_type_definition("app.GUIMisc.MouseHitController")
local mhc_register = nil
for _, mt in ipairs(mhc_td and mhc_td:get_methods() or {}) do
    if mt:get_name() == "register" and mt:get_num_params() == 6 then mhc_register = mt end
end
if mhc_register then
    sdk.hook(mhc_register, function(args)
        if coop8_gamemenu_gen ~= GEN or not S.reg then return end
        pcall(function()
            local R = S.reg
            if os.clock() - R.t > 0.1 or os.clock() < R.t or sdk.to_int64(args[2]) ~= R.hit then return end
            local key = sdk.to_int64(args[3]) & 0xFFFFFFFF
            if R.seen[key] then
                R.dups = R.dups + 1
                args[3] = sdk.to_ptr(COOP_KEY + R.dups - 1)
            else
                R.seen[key] = true
            end
        end)
    end, function(ret) return ret end)
else
    log("no MouseHitController.register: the Co-op line takes no clicks")
end
-- The help line for our line / the page's lines.
hook("scrollListSelectionChanged", function(args) end, function(ret)
    if coop8_gamemenu_gen ~= GEN then return ret end
    pcall(function()
        local m = main_menu()
        local sel = m and selected(m)
        if not sel then return end
        if #S.pages > 0 then keep_hint(m)
        elseif S.coop_index and sel == S.coop_index then show_hint(HINT) end
    end)
    return ret
end)
-- Decisions: on the Co-op line, or on any row of a page. Run in the frame callback, not inside the game's input.
for _, name in ipairs(HANDLERS) do
    hook(name, function(args)
        if coop8_gamemenu_gen ~= GEN or S.bypass then return end
        local skip = false
        pcall(function()
            local sel = selected(sdk.to_managed_object(args[2]))
            local mouse = (mouse_buttons() & MOUSE_L) == MOUSE_L         -- a click, not Enter / the pad
            if mouse and S.guard_t and os.clock() < S.guard_t then
                skip = true
                log("click ignored: right after the page changed (" .. name .. ")")
                return
            end
            if #S.pages > 0 then
                skip, S.pending = true, { run = sel, mouse = mouse }
                log("decision on row " .. tostring(sel and sel + 1) .. " of a page (" .. name .. (mouse and ", click)" or ")"))
            elseif S.coop_index and sel == S.coop_index then
                skip, S.pending = true, { open = true, row = sel, mouse = mouse }
                log("Co-op chosen (" .. name .. (mouse and ", click)" or ")"))
            elseif START_HANDLERS[name] and type(coop8_gamemenu_start_gate) == "function" then
                -- (the co-op lobby, 2026-12-21) a start from the game's own list while hosting: the lobby's Ready check
                local okg, page = pcall(coop8_gamemenu_start_gate, name)
                if okg and page then
                    skip, S.pending = true, { page = page, row = sel, mouse = mouse }
                    log("start held for the Ready check (" .. name .. ")")
                end
            end
        end)
        if skip then return sdk.PreHookResult.SKIP_ORIGINAL end
    end, function(ret) return ret end)
end
-- Leaving the main menu (a game starts, back to the title): the game's list as it was.
hook("onHide", function(args)
    if coop8_gamemenu_gen ~= GEN then return end
    if coop8_gamemenu_hidden then pcall(coop8_gamemenu_hidden) end      -- (the lobby's look: the game's own again)
    if #S.pages == 0 and S.extra == 0 then return end
    pcall(function()
        S.pages = {}
        game_list(sdk.to_managed_object(args[2]))
        log("main menu hidden: the game's list is back")
    end)
end, function(ret) return ret end)

-- The game's rows are drawn again a frame or two after their count changes (leaving a page, the game's own setup):
-- the Co-op line's text is checked every frame for a moment after a change, then four times a second while the main
-- menu shows.
local function drawn(m)
    local go = safe(m.call, m, "get_GameObject")
    return go ~= nil and safe(go.call, go, "get_DrawSelf") == true
end
-- Back on a page: Esc / Backspace / the pad's B / a right click, read directly (the main menu never asks the game for
-- "cancel": Esc did nothing on a page, bot test 2026-11-29; a right click is Back on the game's own sub-screens, such as
-- the difficulty choice). New presses only; the pad's buttons as coop8_menu.lua reads them.
local PAD_B, PAD_B_RAW = 262144, 128
local pad_td = sdk.find_type_definition("via.hid.GamePad")
local function back_pressed()
    local k = (coop8_split_keys == nil or coop8_split_keys()) and (safe(reframework.is_key_down, reframework, 0x1B) == true or safe(reframework.is_key_down, reframework, 0x08) == true)
    local own = coop8_split_buttons and coop8_split_buttons()      -- (split screen: this player's controller only)
    local b = 0
    local gp = safe(sdk.get_native_singleton, "via.hid.GamePad")
    local dev = gp and pad_td and safe(sdk.call_native_func, gp, pad_td, "getMergedDevice", 0)
    b = own or math.floor(tonumber(dev and safe(dev.call, dev, "get_Button")) or 0)
    local by_key = k or (b & PAD_B) == PAD_B or (b & PAD_B_RAW) == PAD_B_RAW
    local by_mouse = (mouse_buttons() & MOUSE_R) == MOUSE_R
    local down = by_key or by_mouse
    local was = S.back_down
    S.back_down = down
    -- a right click is the mouse's: the cursor then stays on the row under the pointer, as after a click (review
    -- 2026-11-29: put back on the line a page came from, a click without a move ran that line, Quick join say)
    return down and not was, by_mouse and not by_key
end
re.on_frame(function()
    if coop8_gamemenu_gen ~= GEN then return end
    local now = os.clock()
    local busy = S.pending ~= nil or #S.pages > 0 or S.repair
    if not busy and now > (S.hot_until or 0) and now - (S.watch_t or -1) < 0.25 then return end
    if not busy and coop8_in_play and coop8_in_play() then S.watch_t = now return end     -- (no menu search in play)
    S.watch_t = now
    S.act = nil                     -- (only ever set while a decision runs; never left over after an error)
    local ok, err = pcall(function()
        local m = main_menu()
        if not busy then
            if S.upgrade and m and drawn(m) then                -- (a reload over v0.4's line: the list set up again)
                S.upgrade = false
                log("moving the Co-op line under Continue")
                game_list(m)
                return
            end
            if m and S.coop_index and drawn(m) then
                -- unscrolled, the game writes its rows' texts and click zones again for the rows as they now are
                -- (review 2026-11-29: it may write them only when its cursor moves)
                if unscroll(m) then pcall(m.call, m, "setupScrollList") end
                label_line(m)
            end
            return
        end
        if not m then
            if #S.pages > 0 then log("the main menu is gone: pages closed") end
            S.pages, S.pending = {}, nil
            S.repair = S.extra > 0                    -- the added entries come off when the menu is back
            return
        end
        if S.repair then
            log("a page's rows or entries were left in the game's list: its own list again")
            game_list(m)
            return
        end
        local P = S.pending
        S.pending = nil
        if P and P.open then
            S.act = { mouse = P.mouse, row = P.row }      -- (how the cursor lands: see cursor_for)
            local page = S.root and eval(S.root)
            if page then coop8_gamemenu_open("main", page) else log("Co-op chosen, no page registered") end
            S.act = nil
        elseif P and P.page then
            S.act = { mouse = P.mouse, row = P.row }
            coop8_gamemenu_open("main", P.page)
            S.act = nil
        elseif P and P.back then
            coop8_gamemenu_back("main")
        elseif P and P.run then
            local line = page_lines(top())[P.run + 1]
            if line and line.run then
                S.act = { mouse = P.mouse, row = P.run }
                local okr, errr = pcall(line.run, now)
                S.act = nil
                if not okr then log("line error: " .. tostring(errr)) end
            end                   -- (a decision outside the page's rows - a click's release where a longer list was - does nothing)
        end
        if #S.pages > 0 then
            local back, by_mouse = back_pressed()
            if back and drawn(m) then
                log("back on a page (" .. (by_mouse and "right click" or "key or pad") .. ")")
                if by_mouse then S.act = { mouse = true, row = selected(m) } end
                coop8_gamemenu_back("main")
                S.act = nil
                return
            end
            if S.texts_t and now - S.texts_t > 0.5 then S.texts_t = now coop8_gamemenu_refresh("main") end
            unscroll(m)
            write_texts(m)
            keep_hint(m)
        else
            S.back_down = nil
        end
    end)
    if not ok then log("frame error: " .. tostring(err)) end
end)
-- The co-op lobby's look (2026-12-21): while the lobby page is the root of the pages shown, the game's list is the
-- lobby's column on the left (its "main/c_layout/sl_list" panel moved there: its rows' click zones follow, bot B; its
-- rows' texts written from the left and in capitals, the selected row's line under their start), and the game's logo
-- hides ("main/c_intro": "resident evil" and "VILLAGE"). The rest of the lobby's screen is coop8_lobbyui.lua's (the
-- game's own GUI elements); where that can't be made, the lobby's header is drawn here in REFramework's font
-- (coop8_lobby_info()). All put back when the lobby leaves, the menu hides (onHide) or this script is loaded again.
--   coop8_gamemenu_lobby_look(on)   applies at once; coop8_gamemenu_look_state() -> { list_x, list_x_game, list_y,
--   list_y_game, logo_visible, header_shown, rows_left }; coop8_gamemenu_lobby_root(pages) -> is the lobby the root
local LOOK_X, LOOK_Y = 286, 462         -- the list's place in the lobby (rows 380 wide around it: their texts from 96)
local LOOK_LINE_X = -60                 -- the selected row's line (260 wide), under the start of the text
local function look_parts()
    local m = main_menu()
    local go = m and safe(m.call, m, "get_GameObject")
    local gui = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.gui.GUI"))
    local function child(x, name)
        local k = x and safe(x.call, x, "get_Child")
        local n = 0
        while k and n < 50 and safe(k.call, k, "get_Name") ~= name do k = safe(k.call, k, "get_Next") n = n + 1 end
        return k
    end
    local main = child(gui and safe(gui.call, gui, "get_View"), "main")
    return child(child(main, "c_layout"), "sl_list"), child(main, "c_intro"), child
end
-- the rows' texts from the left (4 = LeftCenter) or as the game has them (5 = CenterCenter), their line with them
local function look_rows(sl, child, left)
    local row = sl and safe(sl.call, sl, "get_Child")
    local n = 0
    while row and n < 20 do
        local t, line = child(row, "m_name"), child(row, "tex_line")
        local want = left and 4 or 5
        if t and safe(t.call, t, "get_PageAlignment") ~= want then
            pcall(t.call, t, "set_PageAlignment", want)
            pcall(t.call, t, "set_LetterAlignment", want)
        end
        local lp = line and safe(line.call, line, "get_Position")
        local lx = left and LOOK_LINE_X or 0
        if lp and math.abs(lp.x - lx) > 0.5 then pcall(line.call, line, "set_Position", Vector3f.new(lx + 0.0, lp.y, lp.z)) end
        row = safe(row.call, row, "get_Next")
        n = n + 1
    end
end
-- The lobby shows: the Co-op page of a session is the root, and the session is still on (owner 2026-12-21: every menu
-- as it was, the new look only for a co-op lobby that is really up; a session that ends under one of the lobby's
-- pages takes the look with it at once)
function coop8_gamemenu_lobby_root(pages)
    local p = pages and pages[1]
    if p == nil or p.title ~= "Co-op lobby" then return false end
    local s = coop8_session and safe(coop8_session)
    return type(s) == "table" and (s.state == "hosting" or s.state == "joined")
end
function coop8_gamemenu_lobby_look(on)
    if coop8_gamemenu_gen ~= GEN then return false end
    local sl, intro, child = look_parts()
    local p = sl and safe(sl.call, sl, "get_Position")
    if on then
        if (not S.look or not S.look_x0) and p then S.look_x0, S.look_y0 = p.x, p.y end
        if not S.look and intro then S.look_logo = safe(intro.call, intro, "get_Visible") end
        if p and S.look_x0 and (math.abs(p.x - LOOK_X) > 0.5 or math.abs(p.y - LOOK_Y) > 0.5) then
            pcall(sl.call, sl, "set_Position", Vector3f.new(LOOK_X + 0.0, LOOK_Y + 0.0, p.z))
        end
        look_rows(sl, child, true)
        if intro then pcall(intro.call, intro, "set_Visible", false) end
        local was = S.look
        S.look = true
        if not was then local m = main_menu() if m then pcall(write_texts, m) end end
    else
        if p and S.look_x0 and S.look then pcall(sl.call, sl, "set_Position", Vector3f.new(S.look_x0 + 0.0, (S.look_y0 or p.y) + 0.0, p.z)) end
        if S.look then look_rows(sl, child, false) end
        if intro and S.look then pcall(intro.call, intro, "set_Visible", S.look_logo ~= false) end
        local was = S.look
        S.look, S.look_x0, S.look_y0, S.look_logo = false, nil, nil, nil
        if was then local m = main_menu() if m then pcall(write_texts, m) end end
    end
    return true
end
-- REFramework's "Reset scripts": the game's own list back where it was (the next copy would take ours for the game's)
pcall(re.on_script_reset, function() if coop8_gamemenu_gen == GEN and S.look then pcall(coop8_gamemenu_lobby_look, false) end end)
local function header_lines()
    local info = S.look and coop8_lobby_info and safe(coop8_lobby_info)
    return type(info) == "table" and info or nil
end
-- the header is coop8_lobbyui.lua's when it has its screen up
local function native_header() return coop8_lobbyui_ready ~= nil and coop8_lobbyui_ready() == true end
function coop8_gamemenu_look_state()
    local sl, intro, child = look_parts()
    local p = sl and safe(sl.call, sl, "get_Position")
    local row = sl and safe(sl.call, sl, "get_Child")
    local t = row and child(row, "m_name")
    return { list_x = p and p.x, list_x_game = S.look and S.look_x0 or (p and p.x), list_y = p and p.y, list_y_game = S.look and S.look_y0 or (p and p.y),
        logo_visible = intro and safe(intro.call, intro, "get_Visible") == true,
        header_shown = S.look == true and (native_header() or header_lines() ~= nil), rows_left = t ~= nil and safe(t.call, t, "get_PageAlignment") == 4 }
end
-- the lobby's look is on (coop8_stage.lua: the field and its camera only then)
function coop8_gamemenu_lobby_shown() return S.look == true end
-- what the onHide hook runs for the look (and the tests)
function coop8_gamemenu_hidden()
    if S.look then pcall(coop8_gamemenu_lobby_look, false) end
    S.look_auto = false
end
local LF = { fonts = nil }
local function look_fonts(H)
    if LF.fonts ~= nil and LF.h == H then return LF.fonts end
    LF.fonts, LF.h = false, H
    if not (imgui and imgui.load_font and imgui.push_font) then return false end
    local k = math.max(0.75, math.min(2.2, H / 1080))
    local ok1, big = pcall(imgui.load_font, nil, math.max(14, math.floor(26 * k)))
    local ok2, small = pcall(imgui.load_font, nil, math.max(11, math.floor(16 * k)))
    if ok1 and ok2 and big and small then LF.fonts = { big = big, small = small, t = os.clock() } end
    return LF.fonts
end
local function look_text(s, cx, y, col, size)
    local f = LF.fonts and os.clock() - LF.fonts.t > 1.0 and LF.fonts[size] or nil
    if f then pcall(imgui.push_font, f) end
    local v = imgui.calc_text_size and safe(imgui.calc_text_size, s)
    local w = v and v.x or #s * (size == "big" and 12 or 8)
    pcall(draw.text, s, cx - w / 2 + 1, y + 1, 0xC0000000)
    pcall(draw.text, s, cx - w / 2, y, col)
    if f then pcall(imgui.pop_font) end
end
local function look_frame(now)
    if S.look_gen ~= GEN then                 -- (loaded again: the last copy's look put back first)
        S.look_gen = GEN
        if S.look then coop8_gamemenu_lobby_look(false) log("the lobby's look from before the reload put back") end
        S.look_auto = false
    end
    local want = coop8_gamemenu_lobby_root(S.pages) and main_menu() ~= nil
    if want ~= (S.look_auto == true) then
        S.look_auto = want
        coop8_gamemenu_lobby_look(want)
    elseif S.look then
        coop8_gamemenu_lobby_look(true)       -- (kept where it is: the game may lay its list out again)
    end
    if not S.look then return end
    if coop8_menu_game_screen and coop8_menu_game_screen(now) ~= "main" then return end
    if native_header() then return end
    local info = header_lines()
    if not info then return end
    local size = safe(imgui.get_display_size)
    local W, H = size and size.x or 1920, size and size.y or 1080
    look_fonts(H)
    local vw = math.min(W, H * 16 / 9)
    local vh = vw * 9 / 16
    local ox, oy, k = (W - vw) / 2, (H - vh) / 2, vh / 1080
    local cx = ox + LOOK_X * k
    local y = oy + 300 * k
    look_text(tostring(info.title or "Co-op lobby"), cx, y, 0xFFDCE7EC, "big")
    y = y + 44 * k
    for _, line in ipairs(info.lines or {}) do
        look_text(tostring(line), cx, y, 0xFFB8C0C4, "small")
        y = y + 26 * k
    end
end
re.on_frame(function()
    if coop8_gamemenu_gen ~= GEN then return end
    local ok, err = pcall(look_frame, os.clock())
    if not ok and os.clock() - (S.look_err_t or -100) > 10 then S.look_err_t = os.clock() log("lobby look error: " .. tostring(err)) end
end)

log("loaded (generation " .. GEN .. ")")
