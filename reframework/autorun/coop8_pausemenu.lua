-- coop8_pausemenu.lua: village-coop's "Co-op" line in the game's own pause menu, and the co-op pages shown in that
-- same list: the game's font, cursor, sounds, mouse, keyboard and pad. F9 (and both sticks in) still open the drawn
-- co-op menu (coop8_menu.lua), with the same settings.
--
-- Facts (bot B, 2026-11-30; SYNC_STATUS.md "Game menus"):
--   * the pause menu is the GameObject "GUIPause" (app.GUIPauseMenu). Its rows show its data unit's Items
--     (getMenuData().Items: Restart, Options, Controls, Photo Mode, Quit Game; MenuItemID.Hash 518296021, 2351073725,
--     94376261, 1953507094, 3184427126), at most ScrollController.maxRow / ScrollList.ItemMax rows (5); the list makes
--     ItemMax + 1 row objects. The game runs setupScrollList on every cursor move (row texts, click zones). The
--     cursor wraps (Up on the first line, Down on the last) without scrolling the list.
--   * a decision goes by the data item on that row (Options in twice, row 3 "Controls" still called onKeyHelp): so the
--     Options item put in again right under Options is our line, and its decision calls onOption, which the pre-hook
--     below turns into opening the co-op page. Not every line calls a handler: Restart opened its question box
--     ("Restart from previous save?") without calling any GUIPauseMenu method (the item's own state, SELECT_00), and
--     so may Quit Game ("Quit the game and return to the main menu?").
--   * the pause menu's cancel: GUIManager.isInputRequested(343557386 = Esc / the pad's B, 1883353458 = a right click)
--     asked by the GUIPauseMenu each frame; true closes the pause menu.
-- How: the game's data gets the Options item a second time under Options (the same object twice in a row: found again
-- after a reload, never put in twice); maxRow and ItemMax 6; after each of the game's setups the row count is set to
-- the data's and every row's text written (the game's own localized name; "Co-op" on ours). A page: its lines on the
-- rows (6 at most), the count set to the page's. Its rows must never be the game's Restart / Quit: while pages show,
-- FRONT more Options items sit in front of the game's data, before its Restart (one for every row object), so any
-- decision there calls onOption, which runs the page's line instead (skipping the game's void handler; if that ever
-- failed, the Options screen would open, nothing else). They are known by where they are (anything before Restart),
-- not by a count, and taken off when the pages close, at the pause menu's next setup if they were left (a reload,
-- REFramework's "Reset scripts"), and when the pause menu closes. After a click closes the pages they stay GUARD s
-- longer, with the game's lines written on them: a double click's second click then hits an Options item and is
-- ignored, not Quit Game under the pointer (review 2026-11-30: a double click on Back asked to quit). On a page the
-- cancel is answered "no" and the page goes back instead (the game's list after the last page). Any error: the hooks
-- do nothing, and the pause menu is the game's as it is.
--
-- For the other scripts (the same page format as coop8_gamemenu.lua):
--   coop8_pausemenu_register(fn)    fn() returns the page the Co-op line opens
--   coop8_pausemenu_open(page), coop8_pausemenu_back(), coop8_pausemenu_refresh(), coop8_pausemenu_top(),
--   coop8_pausemenu_state() -> "game" | "page", coop8_pausemenu_lines_max()

local GEN = (coop8_pausemenu_gen or 0) + 1
coop8_pausemenu_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_pausemenu] " .. tostring(msg)) end end

local LINE = "Co-op"
local HINT = "Your friend, the session, co-op settings."
local MAX_LINES = 6                       -- the pause list's rows with ItemMax 6
local FRONT = MAX_LINES + 2               -- Options items in front of the game's data while pages show (>= row objects)
local OPTIONS_HASH = 2351073725           -- MenuItemID.Hash of the pause menu's Options item (bot B, 2026-11-30)
local RESTART_HASH = 518296021            -- ... and of Restart, its first line in the story (other modes: left alone)
local CANCEL_KEYS = { [343557386] = true, [1883353458] = true }    -- Esc / the pad's B, a right click
local HANDLERS = { "onRestart", "onOption", "onKeyHelp", "onRecord", "onPhotoMode", "onQuit", "onRogueQuit", "onRogueRestart" }
local MOUSE_L = 1
local GUARD = 0.3                         -- s after a page changes: a click then is a double click's second
local ZONE_KEY = 3221226001               -- our click zones' keys (see the register hook)

coop8_pausemenu_data = coop8_pausemenu_data or {}
local S = coop8_pausemenu_data
S.pages, S.pending, S.back_req, S.act, S.closing = {}, nil, false, nil, nil
S.repair = true                           -- front items left by an earlier copy of this script: off at the first look

local function addr(o) return o and safe(o.get_address, o) end
local function pause_menu()
    local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIPause")
    return go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu")) or nil
end
local function drawn(pm)
    local go = safe(pm.call, pm, "get_GameObject")
    return go ~= nil and safe(go.call, go, "get_DrawSelf") == true
end
local function data_items(pm)
    local u = safe(pm.call, pm, "getMenuData")
    return u and safe(u.get_field, u, "Items")
end
local function count_of(l) return l and safe(l.call, l, "get_Count") or 0 end
local function item_at(l, i) return safe(l.call, l, "get_Item", i) end
local function item_hash(it)
    local id = it and safe(it.get_field, it, "MenuItemID")
    return id and safe(id.get_field, id, "Hash")
end
local msg_get = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
local function item_name(it)
    local g = it and safe(it.get_field, it, "NameMessageGUID")
    return g and safe(msg_get.call, msg_get, nil, g) or nil
end
local function selected(pm)
    local sl = safe(pm.call, pm, "get_scrollList")
    return sl and safe(sl.call, sl, "get_SelectedIndex")
end
local function rows_of(pm)
    local sl = safe(pm.call, pm, "get_scrollList")
    local rows = sl and safe(function() return coop8_elements(sl:call("get_Items")) end) or {}
    return sl, rows
end
local function row_text(row)
    local c = safe(row.call, row, "get_Child")
    while c do
        if safe(c.call, c, "get_Name") == "m_name" then return c end
        c = safe(c.call, c, "get_Next")
    end
    return nil
end
local function set_text(row, want)
    local t = row and row_text(row)
    if t and safe(t.call, t, "get_Message") ~= want then pcall(t.call, t, "set_Message", want) end
    if row and safe(row.call, row, "get_Visible") ~= true then pcall(row.call, row, "set_Visible", true) end
end
local function eval(v, ...) if type(v) == "function" then return v(...) end return v end
local function line_text(line)
    local ok, label, v2 = pcall(eval, line.label)
    local value = line.value ~= nil and eval(line.value) or v2
    label = ok and tostring(label or "") or "?"
    if value ~= nil and value ~= "" then return label .. ": " .. tostring(value) end
    return label
end
local function line_key(line)
    local ok, label = pcall(eval, line and line.label)
    return ok and tostring(label or "") or ""
end
local function same_line(lines, key)
    if key then for i, line in ipairs(lines) do if line_key(line) == key then return i - 1 end end end
    for i, line in ipairs(lines) do if line.note then return i - 1 end end
    return math.max(0, #lines - 1)
end
-- The cursor on row i, the way the pointer puts it there (selectItem). setCursorIndex and then setSelectedIndex scrolls the list by i and back,
-- and after that the pointer on the row above took row i, until the page closed: a page opened by a click on its second line changed the
-- second setting for the first (bot B 2026-12-26, t_pm_pointer.py: 0 pages of 3, with selectItem 3 of 3). Only a scrolled list needs the two.
local function put_cursor(sl, i)
    local row = safe(sl.call, sl, "get_ScrollIndex") == 0 and safe(function() return coop8_elements(sl:call("get_Items"))[i + 1] end)
    if row and pcall(sl.call, sl, "selectItem", row) and safe(sl.call, sl, "get_SelectedIndex") == i then return end
    pcall(sl.call, sl, "setCursorIndex(System.Int32, System.Boolean)", i, false)
    pcall(sl.call, sl, "setSelectedIndex(System.Int32, System.Boolean)", i, false)
end
-- The list's two counts, both the lines shown (as in the main menu, coop8_gamemenu.lua): with ItemMax left at 6 under a page of 5 or
-- fewer, the wheel on its last line slid every row up one, for good (bot B 2026-12-26). The game's list gets its 6 back in ensure_entry.
local function set_counts(sl, n)
    if (safe(sl.call, sl, "get_ItemMax") or 0) < n then sl:call("set_ItemMax", n) end       -- (never fewer than in use)
    sl:call("set_ItemCount", n)
    if safe(sl.call, sl, "get_ItemMax") ~= n then sl:call("set_ItemMax", n) end
end
-- The cursor's row when rows change: the clicked row after a click (S.act), else `other`.
local function cursor_for(n, other)
    local a = S.act
    local at = (a and a.mouse and a.row) or other or 0
    return math.max(0, math.min(at, n - 1))
end
local mouse_td = sdk.find_type_definition("via.hid.Mouse")
local function mouse_left()
    if coop8_split_keys and not coop8_split_keys() then return false end
    local ms = safe(sdk.get_native_singleton, "via.hid.Mouse")
    local dev = ms and mouse_td and safe(sdk.call_native_func, ms, mouse_td, "get_MergedDevice")
    if not dev then return false end
    local b = 0
    for _, g in ipairs({ "get_Button", "get_ButtonDown", "get_ButtonUp" }) do b = b | math.floor(tonumber(safe(dev.call, dev, g)) or 0) end
    return (b & MOUSE_L) == MOUSE_L
end
-- Help line (the GUIGuide GUI's description text, as in the main menu).
local function guide_text()
    local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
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

-- The game's data -------------------------------------------------------------------------------------------------
-- The story's pause menu: Restart first (0), or right after our FRONT Options items (FRONT). Any other menu (no
-- Restart, or other items before it): nil, and it is left alone.
local function lead(l)
    local k = nil
    for i = 0, count_of(l) - 1 do if item_hash(item_at(l, i)) == RESTART_HASH then k = i break end end
    if k == nil or (k ~= 0 and k ~= FRONT) then return nil end
    for i = 0, k - 1 do if item_hash(item_at(l, i)) ~= OPTIONS_HASH then return nil end end
    return k
end
local function options_item(l, from)
    for i = from or 0, count_of(l) - 1 do
        local it = item_at(l, i)
        if item_hash(it) == OPTIONS_HASH then return it end
    end
    return nil
end
-- Our Co-op entry: the Options item twice in a row after Restart (the second one is ours); its index, or nil.
local function find_entry(l, k)
    for i = (k or 0) + 1, count_of(l) - 1 do
        local a, b = item_at(l, i - 1), item_at(l, i)
        if a and b and addr(a) == addr(b) and item_hash(b) == OPTIONS_HASH then return i end
    end
    return nil
end
-- The pages' rows: FRONT Options items in front of the game's data (see the top). On: put in once. Off: every Options
-- item before Restart taken out (only those).
local function front_on(pm)
    local l = data_items(pm)
    local k = l and lead(l)
    if not k then return false end
    if k > 0 then return true end
    local opt = options_item(l, k)
    if not opt then return false end
    for _ = 1, FRONT do l:call("Insert", 0, opt) end
    return true
end
local function front_off(pm)
    local l = pm and data_items(pm)
    local k = l and lead(l)
    if not k then return false end
    for _ = 1, k do
        if item_hash(item_at(l, 0)) ~= OPTIONS_HASH then break end
        l:call("RemoveAt", 0)
    end
    return true
end
local function front_count(pm)
    local l = data_items(pm)
    return l and lead(l) or 0
end

-- The Co-op line ------------------------------------------------------------------------------------------------
-- Before the game builds the rows: front items left from before taken off (no page, not closing), our entry in its
-- data (once), and six rows. Only in the story's pause menu (Restart, an Options item, at most 5 lines of the game's
-- own): another mode's menu (The Mercenaries, the DLC's) is left as it is.
local function ensure_entry(pm)
    local l = data_items(pm)
    local k = l and lead(l)
    if not k then S.coop_at = nil return end
    if k > 0 and #S.pages == 0 and not S.closing then
        front_off(pm)
        log("pages' rows left from before: taken off")
        k = lead(l) or 0
    end
    local at = find_entry(l, k)
    if not at and k > 0 then S.coop_at = nil return end       -- (pages show: nothing put in under them)
    if not at then
        local n = count_of(l)
        local opt = nil
        for i = k, n - 1 do if item_hash(item_at(l, i)) == OPTIONS_HASH then opt = i break end end
        if not opt or n >= MAX_LINES then S.coop_at = nil return end
        l:call("Insert", opt + 1, item_at(l, opt))
        at = opt + 1
        log("Co-op line added (line " .. (at + 1) .. " of " .. count_of(l) .. ")")
    end
    S.coop_at = at - k                                         -- (its row, counted from Restart's)
    local c = safe(pm.call, pm, "get_scrollController")
    if c and (safe(c.call, c, "get_maxRow") or 0) < MAX_LINES then pcall(c.call, c, "set_maxRow", MAX_LINES) end
    local sl = safe(pm.call, pm, "get_scrollList")
    -- (while a page shows: its own count, set_counts. Six and back in every setup put the cursor on the first row each time, and that is a
    -- cursor move with a setup of its own: every frame, bot B 2026-12-26)
    if sl and #S.pages == 0 and (safe(sl.call, sl, "get_ItemMax") or 0) < MAX_LINES then pcall(sl.call, sl, "set_ItemMax", MAX_LINES) end
end
-- After the game's setup: all of the game's lines shown, each with its item's name, "Co-op" on ours (with front items
-- still there - a click just closed the pages - the names of the game's own items after them).
local function label_rows(pm)
    if #S.pages > 0 or not S.coop_at then return end
    local l = data_items(pm)
    local k = l and lead(l)
    local sl, rows = rows_of(pm)
    if not (k and sl) then return end
    local n = math.min(count_of(l) - k, MAX_LINES)
    pcall(set_counts, sl, math.max(1, n))
    for i = 0, n - 1 do
        local want = (i == S.coop_at) and LINE or item_name(item_at(l, k + i))
        if want and rows[i + 1] then set_text(rows[i + 1], want) end
    end
    if selected(pm) == S.coop_at then show_hint(HINT) end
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
local function write_texts(pm)
    local p = top()
    if not p or not p.texts then return end
    local _, rows = rows_of(pm)
    for i, want in ipairs(p.texts) do if rows[i] then set_text(rows[i], want) end end
end
local function keep_hint(pm)
    local p = top()
    local sel = selected(pm)
    local line = p and sel and page_lines(p)[sel + 1]
    if line then show_hint(eval(line.hint) or "") end
end
local function render(pm, keep_cursor, start)
    local p = top()
    if not p then return end
    local lines = page_lines(p)
    local key = keep_cursor and p.keys and p.keys[(selected(pm) or 0) + 1] or nil
    p.texts, p.keys = {}, {}
    for i, line in ipairs(lines) do p.texts[i] = line_text(line) p.keys[i] = line_key(line) end
    local sl = safe(pm.call, pm, "get_scrollList")
    if not sl then error("no scroll list") end
    set_counts(sl, math.max(1, #lines))
    local at = 0
    if #lines > 0 then at = keep_cursor and same_line(lines, key) or cursor_for(#lines, start) end
    put_cursor(sl, at)
    write_texts(pm)
    keep_hint(pm)
    S.texts_t = os.clock()
end
-- the game's own list again (place: the cursor on the clicked row after a click, else on the Co-op line)
local function game_list(pm, place)
    S.closing = nil
    front_off(pm)
    pcall(pm.call, pm, "setupScrollList")               -- the game's rows; the post-hook labels them
    label_rows(pm)
    local sl = safe(pm.call, pm, "get_scrollList")
    local n = sl and safe(sl.call, sl, "get_ItemCount") or 0
    if place and S.coop_at and n > 0 and sl then
        local at = cursor_for(n, S.coop_at)
        put_cursor(sl, at)
        show_hint(at == S.coop_at and HINT or "")
    end
end
-- the last page closed by a click: the game's lines written on the front items for GUARD s (see the top)
local function closing_list(pm, row)
    S.closing = { t = os.clock() + GUARD, row = row }
    label_rows(pm)
    local sl = safe(pm.call, pm, "get_scrollList")
    local n = sl and safe(sl.call, sl, "get_ItemCount") or 0
    if sl and n > 0 then put_cursor(sl, math.max(0, math.min(row or 0, n - 1))) end
end

-- The pause menu's cancel on a page (Esc / the pad's B / a right click): answered "no" for the pause menu, and the
-- page goes back instead. Put in at the first page (every GUI asks for its input through this, all the time).
local cancel_hooked = false
local function hook_cancel()
    if cancel_hooked then return end
    cancel_hooked = true
    local gm_td = sdk.find_type_definition("app.GUIManager")
    for _, mt in ipairs(gm_td and gm_td:get_methods() or {}) do
        if mt:get_name() == "isInputRequested" and #(mt:get_param_types() or {}) == 3 then
            sdk.hook(mt, function(args)
                if coop8_pausemenu_gen ~= GEN or #S.pages == 0 then return end
                local st = thread.get_hook_storage()
                local h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                if CANCEL_KEYS[h] then st.h, st.d = h, args[4] else st.h, st.d = nil, nil end
            end, function(ret)
                if coop8_pausemenu_gen ~= GEN or #S.pages == 0 then return ret end
                local st = thread.get_hook_storage()
                local h, d = st.h, st.d
                if not h then return ret end
                st.h, st.d = nil, nil
                local block = false
                pcall(function()
                    if (sdk.to_int64(ret) & 1) ~= 1 then return end
                    local o = d and sdk.to_managed_object(d)
                    if not o or o:get_type_definition():get_full_name() ~= "app.GUIPauseMenu" then return end
                    block = true
                    if not S.back_req then
                        S.back_req = true
                        S.back_mouse = h == 1883353458
                    end
                end)
                if block then return sdk.to_ptr(0) end
                return ret
            end)
        end
    end
end

function coop8_pausemenu_register(fn) if coop8_pausemenu_gen == GEN then S.root = fn end end
function coop8_pausemenu_state() return #S.pages > 0 and "page" or "game" end
function coop8_pausemenu_top() return top() end
function coop8_pausemenu_lines_max() return MAX_LINES end
function coop8_pausemenu_open(page)
    if coop8_pausemenu_gen ~= GEN or type(page) ~= "table" then return false end
    local pm = pause_menu()
    if not pm then return false end
    hook_cancel()
    local from = top()
    if from then from.cursor_key = from.keys and from.keys[(selected(pm) or 0) + 1] or nil end
    local first = #S.pages == 0
    S.closing = nil
    if not front_on(pm) then log("no rows for a page (not the story's pause menu)") return false end
    S.pages[#S.pages + 1] = page
    S.guard_t = os.clock() + GUARD
    if page.on_show then pcall(page.on_show) end
    rebuild(page)
    if first then pcall(pm.call, pm, "setupScrollList") end      -- the rows on the front items (zones, sounds)
    local ok, err = pcall(render, pm, false, 0)
    if not ok then
        log("page error: " .. tostring(err))
        S.pages = {}
        pcall(game_list, pm)
        return false
    end
    return true
end
function coop8_pausemenu_back()
    if coop8_pausemenu_gen ~= GEN or #S.pages == 0 then return false end
    table.remove(S.pages)
    S.guard_t = os.clock() + GUARD
    local pm = pause_menu()
    if not pm then S.pages = {} S.repair = true return false end
    if #S.pages > 0 then
        local p = top()
        if p.on_show then pcall(p.on_show) end
        rebuild(p)
        local ok, err = pcall(render, pm, false, same_line(page_lines(p), p.cursor_key))
        if not ok then log("page error: " .. tostring(err)) S.pages = {} pcall(game_list, pm, true) end
    elseif S.act and S.act.mouse then
        pcall(closing_list, pm, S.act.row)
    else
        pcall(game_list, pm, true)
    end
    return true
end
function coop8_pausemenu_refresh()
    if coop8_pausemenu_gen ~= GEN or #S.pages == 0 then return end
    local p = top()
    local before = #page_lines(p)
    rebuild(p)
    local lines = page_lines(p)
    local pm = pause_menu()
    if not pm then return end
    if #lines ~= before or #lines ~= (p.texts and #p.texts or -1) then pcall(render, pm, true) return end
    local sel = selected(pm)
    if sel and p.keys and p.keys[sel + 1] ~= line_key(lines[sel + 1]) then pcall(render, pm, true) return end
    for i, line in ipairs(lines) do p.texts[i] = line_text(line) p.keys[i] = line_key(line) end
    write_texts(pm)
end

-- Hooks ---------------------------------------------------------------------------------------------------------
local pm_td = sdk.find_type_definition("app.GUIPauseMenu")
local function hook(name, pre, post)
    local mt = pm_td and pm_td:get_method(name)
    if not mt then log("no method " .. name) return end
    sdk.hook(mt, pre, post)
end
hook("setupScrollList", function(args)
    if coop8_pausemenu_gen ~= GEN then return end
    -- this setup's click zones: the controller and the keys registered so far; a setup inside another gets its own
    -- and gives the outer one back after (as in the main menu)
    S.reg_stack = S.reg_stack or {}
    if #S.reg_stack > 8 then S.reg_stack = {} end
    S.reg_stack[#S.reg_stack + 1] = S.reg or false
    S.reg = nil
    pcall(function()
        local pm = sdk.to_managed_object(args[2])
        ensure_entry(pm)
        local h = (S.coop_at or #S.pages > 0 or S.closing) and safe(pm.call, pm, "get_mouseHitController")
        S.reg = h and { t = os.clock(), hit = addr(h), seen = {}, dups = 0 } or nil
    end)
end, function(ret)
    if coop8_pausemenu_gen ~= GEN then return ret end
    S.reg = S.reg_stack and table.remove(S.reg_stack) or nil
    if S.reg == false then S.reg = nil end
    pcall(function()
        local pm = pause_menu()
        if not pm then return end
        if #S.pages > 0 then
            local p = top()
            local sl = safe(pm.call, pm, "get_scrollList")
            if sl and p and p.texts then pcall(set_counts, sl, math.max(1, #p.texts)) end
            write_texts(pm)
        else
            label_rows(pm)
        end
    end)
    return ret
end)
-- Every row its own click zone: in the pause menu's setup, a key already registered there is replaced by one of ours
-- (the game gave its spare row the first row's key, bot B 2026-11-30; the same fix as the main menu's, by key, inside
-- the game's own setup only).
local mhc_td = sdk.find_type_definition("app.GUIMisc.MouseHitController")
for _, mt in ipairs(mhc_td and mhc_td:get_methods() or {}) do
    if mt:get_name() == "register" and mt:get_num_params() == 6 then
        sdk.hook(mt, function(args)
            if coop8_pausemenu_gen ~= GEN or not S.reg then return end
            pcall(function()
                local R = S.reg
                if os.clock() - R.t > 0.1 or os.clock() < R.t or sdk.to_int64(args[2]) ~= R.hit then return end
                local key = sdk.to_int64(args[3]) & 0xFFFFFFFF
                if R.seen[key] then
                    R.dups = R.dups + 1
                    args[3] = sdk.to_ptr(ZONE_KEY + R.dups - 1)
                else
                    R.seen[key] = true
                end
            end)
        end, function(ret) return ret end)
    end
end
hook("scrollListSelectionChanged", function(args) end, function(ret)
    if coop8_pausemenu_gen ~= GEN then return ret end
    pcall(function()
        local pm = pause_menu()
        if not pm then return end
        if #S.pages > 0 then keep_hint(pm)
        elseif S.coop_at and selected(pm) == S.coop_at then show_hint(HINT) end
    end)
    return ret
end)
-- Decisions: on the Co-op line, or on any row of a page (run in the frame callback, not inside the game's input).
-- Ignored: any while the pages are closing (the rows are still the front items), and a click within GUARD s of a page
-- change (a double click's second).
for _, name in ipairs(HANDLERS) do
    hook(name, function(args)
        if coop8_pausemenu_gen ~= GEN then return end
        local skip = false
        pcall(function()
            local now = os.clock()
            local sel = selected(sdk.to_managed_object(args[2]))
            local mouse = mouse_left()
            if S.closing then
                skip = true
                log("decision ignored: the pages were just closed (" .. name .. ")")
                return
            end
            if mouse and S.guard_t and now < S.guard_t and now >= S.guard_t - 2 * GUARD then
                skip = true
                log("click ignored: right after the page changed (" .. name .. ")")
                return
            end
            if #S.pages > 0 then
                skip = true
                S.pending = { run = sel, mouse = mouse }
            elseif S.coop_at and sel == S.coop_at then
                skip = true
                S.pending = { open = true, row = sel, mouse = mouse }
                log("Co-op chosen (" .. name .. (mouse and ", click)" or ")"))
            end
        end)
        if skip then return sdk.PreHookResult.SKIP_ORIGINAL end
    end, function(ret) return ret end)
end
-- The pause menu showing / closing: pages closed and the game's data as it was (our Co-op entry stays).
hook("onShow", function(args) end, function(ret)
    if coop8_pausemenu_gen == GEN then S.shown = true end
    return ret
end)
hook("onHide", function(args)
    if coop8_pausemenu_gen ~= GEN then return end
    S.shown = false
    if #S.pages > 0 then log("pause menu closed: pages closed") end
    S.pages, S.pending, S.back_req, S.closing = {}, nil, false, nil
    pcall(function() front_off(sdk.to_managed_object(args[2])) end)
end, function(ret) return ret end)
-- REFramework's "Reset scripts": the game's data as it was before this script's state goes.
pcall(re.on_script_reset, function()
    pcall(function()
        if coop8_pausemenu_gen ~= GEN then return end
        local pm = pause_menu()
        if pm then front_off(pm) end
    end)
end)

local look_t = -100
re.on_frame(function()
    if coop8_pausemenu_gen ~= GEN then return end
    local busy = #S.pages > 0 or S.pending or S.back_req or S.closing
    if not busy then
        -- a look 4 times a second while the pause menu shows (front items left from before, the list scrolled) or
        -- once after a load of this script; nothing in play
        if not S.shown and not S.repair then return end
        local now = os.clock()
        if now - look_t < 0.25 and now >= look_t then return end
        look_t = now
    end
    S.act = nil
    local ok, err = pcall(function()
        local pm = pause_menu()
        if not pm or not drawn(pm) then
            S.pages, S.pending, S.back_req, S.closing = {}, nil, false, nil
            if pm then front_off(pm) end
            S.repair, S.shown = false, false    -- (no pause menu now: its next setup takes front items off)
            return
        end
        local now = os.clock()
        local sl = safe(pm.call, pm, "get_scrollList")
        if not busy then
            if S.repair or front_count(pm) > 0 then
                S.repair = false
                if front_count(pm) > 0 then log("pages' rows left from before: the game's list again") pcall(game_list, pm) end
                return
            end
            -- the list scrolled (not seen: the cursor wraps without it) would put lines under the wrong rows
            local s = sl and safe(sl.call, sl, "get_ScrollIndex")
            if s and s ~= 0 then
                log("the list was scrolled by " .. tostring(s) .. ": put back")
                pcall(game_list, pm)
            end
            return
        end
        if S.closing and now >= S.closing.t then
            S.act = { mouse = true, row = S.closing.row }
            pcall(game_list, pm, true)
            S.act = nil
            return
        end
        local P = S.pending
        S.pending = nil
        if P and P.open then
            S.act = { mouse = P.mouse, row = P.row }
            local page = (S.root and eval(S.root)) or (coop8_menu_pause_page and coop8_menu_pause_page())
            if page then coop8_pausemenu_open(page) else log("Co-op chosen, no page registered") end
            S.act = nil
        elseif P and P.run then
            local line = page_lines(top())[P.run + 1]
            if line and line.run then
                S.act = { mouse = P.mouse, row = P.run }
                local okr, errr = pcall(line.run, now)
                S.act = nil
                if not okr then log("line error: " .. tostring(errr)) end
            end
        end
        if S.back_req then
            S.back_req = false
            if #S.pages > 0 then
                log("back on a page (" .. (S.back_mouse and "right click" or "key or pad") .. ")")
                if S.back_mouse then S.act = { mouse = true, row = selected(pm) } end
                coop8_pausemenu_back()
                S.act = nil
            end
            return
        end
        if #S.pages > 0 then
            -- a page: never scrolled, never a cursor past its lines
            local s = sl and safe(sl.call, sl, "get_ScrollIndex")
            local sel = sl and safe(sl.call, sl, "get_SelectedIndex")
            local n = #page_lines(top())
            if sl and ((s and s ~= 0) or (sel and n > 0 and sel >= n)) then
                log("a page's list was scrolled (" .. tostring(s) .. ", line " .. tostring(sel) .. "): put back")
                put_cursor(sl, math.max(0, math.min(sel or 0, n - 1)))
            end
            if S.texts_t and now - S.texts_t > 0.5 then S.texts_t = now coop8_pausemenu_refresh() end
            write_texts(pm)
            keep_hint(pm)
        end
    end)
    if not ok then log("frame error: " .. tostring(err)) end
end)

-- No pause in co-op (owner 2026-12-20: "making the game not pause if you're in co op and someone opens their inventory or
-- pause menu and make it so the cutscene can't pause too"). The game stops the world in app.PauseManager.updatePauseState
-- and updatePauseForModule(typeBits), each frame a pause is on: the request bits, one per app.PauseType (InGameFull 0 ...
-- InGamePartialNoMovie 7, System 8; the pause menu asks 1, the inventory 32; bots 2026-12-20). With a friend linked
-- (coop8_join_role: host or guest) those two get the bits without the in-game ones: the world, the enemies and a cutscene
-- go on under the pause menu, the inventory and the map, while PauseProxy and the screens still see their pause, so they
-- open and close as usual. (Clearing PauseProxy's own bits instead left the pause menu unable to close.) The System
-- pause stays, but for a minimised window (below). Pure part: -> the bits PauseManager gets.
local INGAME_BITS = 0xFF
function coop8_nopause_bits(bits, linked)
    if not linked or math.type(bits) ~= "integer" then return bits end
    return bits & ~INGAME_BITS
end
coop8_nopause = coop8_nopause or { frames = 0 }
if not coop8_nopause_pm_hooked then
    local pm = sdk.find_type_definition("app.PauseManager")
    local names = { "updatePauseState", "updatePauseForModule" }
    local ok_all = pm ~= nil
    for _, n in ipairs(names) do ok_all = ok_all and pm:get_method(n) ~= nil end
    if ok_all then
        coop8_nopause_pm_hooked = true
        for _, n in ipairs(names) do
            sdk.hook(pm:get_method(n), function(args)
                pcall(function()
                    local b = sdk.to_int64(args[3])
                    if (b & INGAME_BITS) == 0 or not (coop8_nopause_on and coop8_nopause_on()) then return end
                    args[3] = sdk.to_ptr(coop8_nopause_bits(b, true))
                    coop8_nopause.frames = coop8_nopause.frames + 1
                end)
            end, function(ret) return ret end)
        end
    end
    log("no pause in co-op: hooks on PauseManager " .. tostring(coop8_nopause_pm_hooked == true))
end
-- A minimised window (Alt+Tab out of exclusive full screen does it too) raised the System pause: that player's whole world
-- stood still, the enemies they run included, while the friend's went on (bots 2026-12-28; the host's freeze in the mech
-- fight looked the same). GUISupport asks UserServiceManager whether it must pause in the background: with a friend linked
-- the answer is no. The other System pauses (a failed save, a load) don't ask this and stay.
if not coop8_nopause_bg_hooked then
    local um = sdk.find_type_definition("app.UserServiceManager")
    local m = um and um:get_method("get_isNecessaryPauseOnBackground")
    if m then
        coop8_nopause_bg_hooked = true
        sdk.hook(m, function() end, function(ret)
            local ok, on = pcall(function() return coop8_nopause_on and coop8_nopause_on() end)
            if ok and on and (sdk.to_int64(ret) & 0xFF) ~= 0 then
                coop8_nopause.background = (coop8_nopause.background or 0) + 1
                return sdk.to_ptr(0)
            end
            return ret
        end)
    end
    log("no pause for a minimised window in co-op: hook " .. tostring(coop8_nopause_bg_hooked == true))
end
-- An enemy asked for while our game counts itself as paused (the bag, a menu, a close-up) waits at its spawn point, its body in hand and
-- switched off (state SpawnWait, app.Spawn.SpawnInfo.IsCheckPause), though the world goes on here and it comes out in the friend's game. One that
-- a scene brings out missed its moment and was never switched on: Miranda wasn't there at all in one of two games (bots 2026-12-30, owner: "not
-- synced at all"). So with a friend linked it doesn't wait for our pause: the check is dropped as it is asked for, and it comes out one update
-- later. A System pause holds it as ever, and so does a room being loaded (type 1 for a moment, no screen up; the save screen has that type
-- too). Pure: bits: PauseProxy's request bits, screen: a page or the bag is up -> is it let out?
local function screen_up()
    local gm = sdk.get_managed_singleton("app.GUIManager")
    return gm:call("isExclusiveMode") == true or gm:call("isShowingGUIInventory") == true
end
local LOAD_BIT = 2
function coop8_nopause_spawn(bits, linked, screen)
    if linked ~= true or math.type(bits) ~= "integer" then return false end
    if (bits & LOAD_BIT) ~= 0 and not screen then return false end
    return (bits & INGAME_BITS) ~= 0 and (bits & ~INGAME_BITS) == 0
end
function coop8_nopause_spawn_asked(info)
    if info:get_field("IsCheckPause") ~= true or not coop8_nopause_on() then return end
    local bits = sdk.find_type_definition("app.PauseProxy"):get_method("get_pauseRequestBits"):call(nil)
    if not coop8_nopause_spawn(bits, true, screen_up()) then return end
    info:set_field("IsCheckPause", false)
    coop8_nopause.spawns = (coop8_nopause.spawns or 0) + 1
    if coop8_nopause.spawns <= 40 then log("comes out though a menu of ours is open: " .. tostring(info:call("get_GameObject"):call("get_Name"))) end
end
if not coop8_nopause_spawn_hooked then
    local sd = sdk.find_type_definition("app.Spawn.SpawnInfo")
    local m = sd and sd:get_method("spawnAwakeInstance")
    if m then
        coop8_nopause_spawn_hooked = true
        local asked = {}                             -- (the calls under way, innermost last)
        sdk.hook(m, function(args) asked[#asked + 1] = args[2] end, function(ret)
            local a = table.remove(asked)
            pcall(function() coop8_nopause_spawn_asked(sdk.to_managed_object(a)) end)
            return ret
        end)
        -- one held back by something else as it was asked for, and still waiting when a menu of ours opens
        local w = sd:get_method("spawnWaitInstance")
        if w then sdk.hook(w, function(args) pcall(function() coop8_nopause_spawn_asked(sdk.to_managed_object(args[2])) end) end, function(ret) return ret end) end
    end
    log("no pause for an enemy coming out in co-op: hook " .. tostring(coop8_nopause_spawn_hooked == true))
end
-- Picking something up shows it close for 2 s, our game paused; the item itself ends that. Carried off in those 2 s (a story step of the
-- friend's takes us both along), the item was switched off with its room: the close-up and the pause stayed for good, nothing could be used any
-- more and no enemy came out (bots 2026-12-30, pick_warp.py). So one whose item is off for a second is ended here, with the game's own call; the
-- item can be picked up again.   Pure: running: its item, screen: a page or the bag is up (an item looked at out of the bag runs, so it is left alone),
-- off: s since it was first seen off -> "end" / "off" / nil
local CLOSEUP_OFF = 1.0
function coop8_nopause_closeup(linked, on, running, screen, off)
    if not (linked and on) or running or screen then return nil end
    return (off or 0) > CLOSEUP_OFF and "end" or "off"
end
function coop8_nopause_runs(go)                      -- switched off or destroyed: false
    return coop8_alive(go) and go:call("get_Update") == true
end
-- The game's own end of a close-up puts the item back in its place (it hangs before the camera until then), but calls the item too, which would
-- put it in the bag from a room that is gone: so without that call (OnEndDetailSearch, given back after). Then the manager lets go of the pause.
local function end_closeup(im, look, go)
    if coop8_alive(go) then
        local back = look:get_field("OnEndDetailSearch")
        local ok, err = pcall(function()
            look:set_field("OnEndDetailSearch", nil)
            look:call("EndDetailSearch", go)
        end)
        look:set_field("OnEndDetailSearch", back)
        if not ok then log("close-up: the item wasn't put back: " .. tostring(err)) end
    end
    im:call("EndDetailSearch", false)
end
local close_t, close_off = 0, nil
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_pausemenu_gen ~= GEN then return end
    local now = os.clock()
    if now - close_t < 0.25 then return end
    close_t = now
    local ok, err = pcall(function()
        local im = coop8_nopause_on() and sdk.get_managed_singleton("app.InteractManager")
        local look = im and im:get_field("DetailSearchObject")     -- (NowDetailSearch says no once the item is destroyed)
        local go = look and im:get_field("DetailSearchGameObject")
        local act = nil
        if look then act = coop8_nopause_closeup(true, true, coop8_nopause_runs(go), screen_up(), close_off and now - close_off) end
        if act == "end" then
            close_off = nil
            end_closeup(im, look, go)
            coop8_nopause.closeups = (coop8_nopause.closeups or 0) + 1
            log("a close-up left open, its item is switched off: ended")
        elseif act == "off" then close_off = close_off or now else close_off = nil end
    end)
    if not ok and now - (coop8_nopause.err_t or -100) > 10 then coop8_nopause.err_t = now log("close-up look error: " .. tostring(err)) end
end)
-- The same for the pause itself: a note (InteractFile) or an item (InteractItemGet) asks for it and only its own update lets it go. Its room
-- switched off meanwhile, it stayed for good, though the page was closed (bots 2026-12-30, note_press.py off). The pause keeps no name, so what
-- its call added is kept with the object; the object off or gone for a second and no screen up: that one is let go.
-- Pure: held: its bit is still on, running: its object, screen: a page, the bag or a close-up is up, off: s since it was first seen so
function coop8_nopause_left(linked, held, running, screen, off)
    if not held then return "forget" end
    if not linked or running or screen then return nil end
    return (off or 0) > CLOSEUP_OFF and "release" or "off"
end
function coop8_nopause_added(before, after)          -- the in-game type (its bit's number) a call added, or nil
    local b = after & ~before & INGAME_BITS
    if b == 0 then return nil end
    local i = 0
    while (b >> i) & 1 == 0 do i = i + 1 end
    return i
end
coop8_nopause_askers = coop8_nopause_askers or {}    -- { go, bit, name, off }
local function request_bits() return sdk.find_type_definition("app.PauseProxy"):get_method("get_pauseRequestBits"):call(nil) end
function coop8_nopause_asked(before, obj)
    local bit = coop8_nopause_added(before, request_bits())
    if not bit then return end
    local go = obj:call("get_GameObject")
    local L = coop8_nopause_askers
    L[#L + 1] = { go = go, bit = bit, name = tostring(go:call("get_Name")), note = obj:get_type_definition():get_full_name():find("InteractFile", 1, true) ~= nil }
end
if not coop8_nopause_ask_hooked then
    coop8_nopause_ask_hooked = 0
    for _, w in ipairs({ { "app.InteractFile", "OnSuccessInteract" }, { "app.InteractItemGet", "InsertInventory" } }) do
        local td = sdk.find_type_definition(w[1])
        local m = td and td:get_method(w[2])
        if m then
            coop8_nopause_ask_hooked = coop8_nopause_ask_hooked + 1
            local calls = {}
            sdk.hook(m, function(args)
                local ok, b = pcall(function() return sdk.find_type_definition("app.PauseProxy"):get_method("get_pauseRequestBits"):call(nil) end)
                calls[#calls + 1] = { args[2], ok and b or nil }
            end, function(ret)
                local c = table.remove(calls)
                if c and c[2] then pcall(function() coop8_nopause_asked(c[2], sdk.to_managed_object(c[1])) end) end
                return ret
            end)
        end
    end
    log("a note's or an item's pause is remembered: hooks " .. tostring(coop8_nopause_ask_hooked))
end
local function pause_type(bit)                       -- app.PauseType.Value by its bit's number
    for _, f in ipairs(sdk.find_type_definition("app.PauseType"):get_fields()) do
        if f:is_static() and f:get_type():get_full_name() == "app.PauseType.Value" then
            local v = f:get_data(nil)
            if v and v:get_field("V") == bit then return v end
        end
    end
end
local function look_left(now)
    local L = coop8_nopause_askers
    if #L == 0 then return end
    local bits, linked = request_bits(), coop8_nopause_on()
    local screen = screen_up() or sdk.get_managed_singleton("app.InteractManager"):get_field("DetailSearchObject") ~= nil
    for i = #L, 1, -1 do
        local a = L[i]
        local held = (bits & (1 << a.bit)) ~= 0
        local running = held and coop8_nopause_runs(a.go)
        local act = coop8_nopause_left(linked, held, running, screen, a.off and now - a.off)
        if act == "forget" then table.remove(L, i)
        elseif act == "off" then a.off = a.off or now
        elseif act == "release" then
            table.remove(L, i)
            local v = pause_type(a.bit)
            if v then sdk.find_type_definition("app.GlobalService"):get_method("requestReleasePause"):call(nil, v) end
            -- (a note's page muffles the sound; the note itself would end that too)
            if a.note then sdk.find_type_definition("app.InteractHelper"):get_method("Out_InteractFilePauseSE"):call(nil) end
            coop8_nopause.left = (coop8_nopause.left or 0) + 1
            log("a pause left on by " .. a.name .. ", which is switched off: let go (" .. tostring(v ~= nil) .. ")")
        else a.off = nil end
    end
end
local left_t = 0
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_pausemenu_gen ~= GEN then return end
    local now = os.clock()
    if now - left_t < 0.25 then return end
    left_t = now
    local ok, err = pcall(look_left, now)
    if not ok and now - (coop8_nopause.err_t or -100) > 10 then coop8_nopause.err_t = now log("left pause look error: " .. tostring(err)) end
end)
-- (the hooks are installed once and call this global: a reload puts its own in place)
function coop8_nopause_on() return coop8_join_role ~= nil and coop8_join_role() ~= nil end
log("loaded (generation " .. GEN .. ")")
