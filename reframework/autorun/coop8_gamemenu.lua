-- coop8_gamemenu.lua: village-coop's "Co-op" line in the game's own main menu, and the co-op pages shown in that
-- same list: the game's font, cursor, sounds, mouse, keyboard and pad. Facts: SYNC_STATUS.md, "Game menus".
--
-- How: the main menu's list (app.GUIMainMenu.selectMenuList) gets one more entry at its end, the game's own Options
-- item again, so the game's input handling (a click, Enter, the pad's confirm) calls onOption for that line. A
-- pre-hook on the menu's handlers turns a decision on the Co-op line into opening the co-op page and skips the game's
-- handling (void methods only). A page shows its lines in the same rows (the list's count set to the page's, the
-- rows' texts written); a decision on a row reaches the handler of the list entry at that index, which the hooks turn
-- into running the page's line. A page longer than the list gets more Options entries at the end. The game's own
-- entries are never taken out or reordered; only the ones added here are taken off again (from the end, and only if
-- they are still there), and no game object is kept between frames (addresses only). Back (a page's last line, or the
-- game's cancel) shows the previous page, then the game's own list. Every hook does nothing on an error: the menu
-- then works as it does without the mod.
--
-- For the other scripts:
--   coop8_gamemenu_register("main", fn)   fn() returns the page the Co-op line opens
--   a page: { title = "...", lines = { { label = string|fn, value = nil|string|fn, hint = string|fn, run = fn(now) },
--             ... }, on_show = fn(), build = fn() }   (label / value / hint functions are read again twice a second;
--             build, if there, gives the lines afresh then: pages that change with a session's state)
--   coop8_gamemenu_open(menu, page), coop8_gamemenu_back(menu), coop8_gamemenu_refresh(menu),
--   coop8_gamemenu_state(menu) -> "game" | "page", coop8_gamemenu_lines_max(menu),
--   coop8_gamemenu_call(menu, method)     runs one of the menu's own handlers (onContinue...) from a page
-- Only the main menu for now: in play the co-op page stays on F9 / L3 + R3 (coop8_menu.lua);
-- coop8_gamemenu_pause_ok() says false.

local GEN = (coop8_gamemenu_gen or 0) + 1
coop8_gamemenu_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_gamemenu] " .. tostring(msg)) end end

local LINE = "Co-op"
local HINT = "Play together: host or find a session, invite a friend, start together."
local MAX_LINES = 7                    -- rows a page uses (the list's own seven; it isn't scrolled past them)
local CANCEL = { [343557386] = true }   -- GUIManager.isInputRequested hash for cancel (Esc / Backspace / pad B)
local HANDLERS = { "onNewGame", "onLoadGame", "onContinue", "onOption", "onBonusMenu", "onStore", "onCampaignStore" }
local OPTION_TYPE = 1066986038          -- GUIMainMenu.getMenuType of the Options entry (read in bot B, 2026-11-29)

coop8_gamemenu_data = coop8_gamemenu_data or { main = {} }
local S = coop8_gamemenu_data.main
-- Kept across a reload: S.added = { count, item } (the list with our Co-op entry: its length, the entry's address),
-- S.extra (entries added for a page, at the end) and S.page_item (their address). A reload while a page showed
-- takes those off first (S.repair).
S.extra = S.extra or 0
S.repair = S.extra > 0
S.pages, S.pending, S.bypass = {}, nil, false
S.coop_index = S.added and (S.added.count - 1) or nil     -- (a reload at the main menu keeps the line working)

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
    local items = sl and safe(function() return sl:call("get_Items"):get_elements() end) or {}
    return sl, items
end
local function list_of(m) return safe(m.get_field, m, "selectMenuList") end
local function count_of(l) return l and safe(l.call, l, "get_Count") or 0 end
local function selected(m)
    local sl = safe(m.call, m, "get_scrollList")
    return sl and safe(sl.call, sl, "get_SelectedIndex")
end
local function eval(v, ...) if type(v) == "function" then return v(...) end return v end
local function line_text(line)
    local ok, label, v2 = pcall(eval, line.label)
    local value = line.value ~= nil and eval(line.value) or v2
    label = ok and tostring(label or "") or "?"
    if value ~= nil and value ~= "" then return label .. ": " .. tostring(value) end
    return label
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

-- The Co-op line ------------------------------------------------------------------------------------------------
local function coop_present(l)
    return S.added ~= nil and count_of(l) == S.added.count and last_is(l, S.added.item)
end
-- Before the game builds the rows: our entry at the end of its list, and a row for it.
local function ensure_entry(m)
    if #S.pages > 0 or S.repair then return end
    local l = list_of(m)
    if not l then return end
    if not coop_present(l) then
        local item = options_item(m, l)
        if not item then return end
        l:call("Add", item)
        S.added = { count = count_of(l), item = addr(item) }
        S.hot_until = os.clock() + 0.6
        log("Co-op line added (" .. S.added.count .. " lines)")
    end
    S.coop_index = S.added.count - 1
    local sl = safe(m.call, m, "get_scrollList")
    if sl and (safe(sl.call, sl, "get_ItemMax") or 0) < S.added.count then sl:call("set_ItemMax", S.added.count) end
    if sl and safe(sl.call, sl, "get_ItemCount") ~= S.added.count then sl:call("set_ItemCount", S.added.count) end
end
-- After: the line reads "Co-op".
local function label_line(m)
    if #S.pages > 0 or not S.coop_index then return end
    local _, items = rows_of(m)
    local item = items[S.coop_index + 1]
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
        if t and safe(t.call, t, "get_Message") ~= want then pcall(t.call, t, "set_Message", want) end
    end
end
local function keep_hint(m)
    local p = top()
    local sel = selected(m)
    local line = p and sel and page_lines(p)[sel + 1]
    if line then show_hint(eval(line.hint) or "") end
end
local function render(m)
    local p = top()
    if not p then return end
    local lines = page_lines(p)
    p.texts = {}
    for i, line in ipairs(lines) do p.texts[i] = line_text(line) end
    if not grow_list(m, #lines) then error("no list") end
    local sl = safe(m.call, m, "get_scrollList")
    if not sl then error("no scroll list") end
    if (safe(sl.call, sl, "get_ItemMax") or 0) < #lines then sl:call("set_ItemMax", #lines) end
    sl:call("set_ItemCount", #lines)
    pcall(sl.call, sl, "setSelectedIndex(System.Int32, System.Boolean)", 0, false)
    write_texts(m)
    S.texts_t = os.clock()
end
local function game_list(m)
    S.repair = false
    S.hot_until = os.clock() + 0.6
    shrink_list(m)
    local l = list_of(m)
    local sl = safe(m.call, m, "get_scrollList")
    if sl and l then sl:call("set_ItemCount", count_of(l)) end
    pcall(m.call, m, "setupScrollList")                 -- the game's own texts; our pre-hook keeps the Co-op line
end

function coop8_gamemenu_register(menu, fn) if coop8_gamemenu_gen == GEN and menu == "main" then S.root = fn end end
function coop8_gamemenu_state(menu) return (menu == "main" and #S.pages > 0) and "page" or "game" end
function coop8_gamemenu_lines_max(menu) return menu == "main" and MAX_LINES or 0 end
function coop8_gamemenu_pause_ok() return false end
function coop8_gamemenu_open(menu, page)
    if coop8_gamemenu_gen ~= GEN or menu ~= "main" or type(page) ~= "table" then return false end
    local m = main_menu()
    if not m then return false end
    S.pages[#S.pages + 1] = page
    if page.on_show then pcall(page.on_show) end
    rebuild(page)
    local ok, err = pcall(render, m)
    if not ok then
        log("page error: " .. tostring(err))
        S.pages = {}
        pcall(game_list, m)
        return false
    end
    return true
end
function coop8_gamemenu_back(menu)
    if coop8_gamemenu_gen ~= GEN or menu ~= "main" or #S.pages == 0 then return false end
    table.remove(S.pages)
    local m = main_menu()
    if not m then S.pages = {} S.repair = S.extra > 0 return false end
    if #S.pages > 0 then
        local p = top()
        if p.on_show then pcall(p.on_show) end
        rebuild(p)
        local ok, err = pcall(render, m)
        if not ok then log("page error: " .. tostring(err)) S.pages = {} pcall(game_list, m) end
    else
        pcall(game_list, m)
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
    if #lines ~= before or #lines ~= (p.texts and #p.texts or -1) then pcall(render, m) return end
    for i, line in ipairs(lines) do p.texts[i] = line_text(line) end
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
    pcall(function() ensure_entry(sdk.to_managed_object(args[2])) end)
end, function(ret)
    if coop8_gamemenu_gen ~= GEN then return ret end
    pcall(function()
        local m = main_menu()
        if m and #S.pages == 0 then label_line(m) end
    end)
    return ret
end)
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
            if #S.pages > 0 then
                skip, S.pending = true, { run = sel }
                log("decision on row " .. tostring(sel and sel + 1) .. " of a page (" .. name .. ")")
            elseif S.coop_index and sel == S.coop_index then
                skip, S.pending = true, { open = true }
                log("Co-op chosen (" .. name .. ")")
            end
        end)
        if skip then return sdk.PreHookResult.SKIP_ORIGINAL end
    end, function(ret) return ret end)
end
-- The game's cancel while a page shows: back one page instead (the main menu's own cancel would leave it).
for _, mt in ipairs(sdk.find_type_definition("app.GUIManager"):get_methods()) do
    if mt:get_name() == "isInputRequested" and #(mt:get_param_types() or {}) == 3 then
        sdk.hook(mt, function(args)
            if coop8_gamemenu_gen ~= GEN or #S.pages == 0 then return end
            local s = thread.get_hook_storage()
            s.h = sdk.to_int64(args[3]) & 0xFFFFFFFF
            s.d = args[4]
        end, function(ret)
            if coop8_gamemenu_gen ~= GEN or #S.pages == 0 then return ret end
            local swallow = false
            pcall(function()
                local s = thread.get_hook_storage()
                if not s.h or (sdk.to_int64(ret) & 1) == 0 then return end
                if not CANCEL[s.h] then
                    local od = s.d and sdk.to_managed_object(s.d)
                    if od and od:get_type_definition():get_full_name() == "app.GUIMainMenu" then log("input " .. s.h .. " on a page") end
                    return
                end
                local o = s.d and sdk.to_managed_object(s.d)
                if o and o:get_type_definition():get_full_name() == "app.GUIMainMenu" then
                    swallow = true
                    S.pending = { back = true }
                    log("cancel on a page: back")
                end
            end)
            if swallow then return sdk.to_ptr(0) end
            return ret
        end)
    end
end
-- Leaving the main menu (a game starts, back to the title): the game's list as it was.
hook("onHide", function(args)
    if coop8_gamemenu_gen ~= GEN or (#S.pages == 0 and S.extra == 0) then return end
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
-- Back on a page: Esc / Backspace / the pad's B, read directly (the main menu never asks the game for "cancel": Esc
-- did nothing on a page, bot test 2026-11-29). New presses only; the pad's buttons as coop8_menu.lua reads them.
local PAD_B, PAD_B_RAW = 262144, 128
local pad_td = sdk.find_type_definition("via.hid.GamePad")
local function back_pressed()
    local k = (safe(reframework.is_key_down, reframework, 0x1B) == true) or (safe(reframework.is_key_down, reframework, 0x08) == true)
    local b = 0
    local gp = safe(sdk.get_native_singleton, "via.hid.GamePad")
    local dev = gp and pad_td and safe(sdk.call_native_func, gp, pad_td, "getMergedDevice", 0)
    b = tonumber(dev and safe(dev.call, dev, "get_Button")) or 0
    local down = k or (b & PAD_B) == PAD_B or (b & PAD_B_RAW) == PAD_B_RAW
    local was = S.back_down
    S.back_down = down
    return down and not was
end
re.on_frame(function()
    if coop8_gamemenu_gen ~= GEN then return end
    local now = os.clock()
    local busy = S.pending ~= nil or #S.pages > 0 or S.repair
    if not busy and now > (S.hot_until or 0) and now - (S.watch_t or -1) < 0.25 then return end
    S.watch_t = now
    local ok, err = pcall(function()
        local m = main_menu()
        if not busy then
            if m and S.coop_index and drawn(m) then label_line(m) end
            return
        end
        if not m then
            if #S.pages > 0 then log("the main menu is gone: pages closed") end
            S.pages, S.pending = {}, nil
            S.repair = S.extra > 0                    -- the added entries come off when the menu is back
            return
        end
        if S.repair then
            log("entries added for a page were left in the game's list: taken off")
            game_list(m)
            return
        end
        local P = S.pending
        S.pending = nil
        if P and P.open then
            local page = S.root and eval(S.root)
            if page then coop8_gamemenu_open("main", page) else log("Co-op chosen, no page registered") end
        elseif P and P.back then
            coop8_gamemenu_back("main")
        elseif P and P.run then
            local line = page_lines(top())[P.run + 1]
            if line and line.run then
                local okr, errr = pcall(line.run, now)
                if not okr then log("line error: " .. tostring(errr)) end
            end                   -- (a decision outside the page's rows - a click's release where a longer list was - does nothing)
        end
        if #S.pages > 0 then
            if back_pressed() and drawn(m) then log("back key on a page") coop8_gamemenu_back("main") return end
            if S.texts_t and now - S.texts_t > 0.5 then S.texts_t = now coop8_gamemenu_refresh("main") end
            write_texts(m)
            keep_hint(m)
        else
            S.back_down = nil
        end
    end)
    if not ok then log("frame error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
