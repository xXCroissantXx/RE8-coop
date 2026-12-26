-- coop8_lobbyui.lua: village-coop's co-op lobby screen (2026-12-21), drawn in the game's own menu GUI: the game's
-- fonts, its text shadow, its panels. While the lobby page shows (coop8_gamemenu_lobby_shown), the main menu's GUI
-- gets: a dark side behind the list, the title, the session's details (label left, value right), thin rules between
-- the rows, a status card at the bottom left, and over each character in the field their name, status and view
-- (coop8_stage.lua says where). All of it is taken off again when the lobby leaves; the game's own main menu is never
-- changed.
--
-- How (bot B 2026-12-21): the mod makes the game's own GUI elements (via.gui.Text / Rect / Texture / Control) and adds
-- them to the menu's panels. A panel takes only one child without a name, and made elements have no name setter, so
-- each new element gets the NAME of an element the menu already has: a GUI object's name is a pointer (at +0x10) into
-- the GUI file's own names, and the pointer is copied (read back through get_Name before the element is used: a game
-- where that doesn't hold gets no native lobby, coop8_lobbyui_ready() says false, and coop8_gamemenu.lua /
-- coop8_stage.lua draw their plain text instead). Names only have to differ between the children of one parent.
-- Nothing is kept past the menu's GUI: every frame the elements are used only if the panel they hang in is still the
-- one shown and still holds them.
--
-- For the other scripts:
--   coop8_lobbyui_ready()        true once the native screen is up (false: it can't be made here; nil: not tried yet)
--   coop8_lobbyui_tags(list)     coop8_stage.lua, each frame: list[slot] = { gx, gy, name, status, view, hot } in the menu
--                                GUI's 1920x1080 (the point over the head; hot: the pointer is on its icon); returns
--                                { [slot] = { icon = bool, x, y, size (its icon, in the same 1920x1080) } } or nil
--   coop8_lobbyui_state()        (tests) what is up: { built, visible, title, rows, card, tags, fade, children }
--   coop8_lobbyui_model          (tests) a table instead of coop8_lobby_info()

local GEN = (coop8_lobbyui_gen or 0) + 1
coop8_lobbyui_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_lobbyui] " .. tostring(msg)) end end

local NAME_AT = 0x10                   -- a GUI object's name pointer (bot B 2026-12-21)
local X0, COLW = 96, 430               -- the left column, in the menu GUI's 1920x1080
local TITLE_Y, RULE1_Y = 86, 166
local ROW_Y, ROW_STEP, ROWS = 186, 40, 5
local RULE2_Y = 404
local LIST_Y, LIST_STEP, LIST_ROWS = 462, 50, 7     -- the game's list while the lobby shows (coop8_gamemenu.lua moves it)
local CARD_Y, CARD_H = 806, 178
local TAGS = 4
local ICON = 30
local PIC_X, PIC_Y, PIC_W, PIC_H = 1576, 36, 284, 160   -- the chapter's picture, over the players' names in the corner
local ICON_HOT = 38                    -- our own under the pointer: a click changes our view
local FADE_IN, FADE_FLASH = 0.45, 0.40
local PRI_FRONT, PRI_FADE = 3, 9
local VALUE_MAX, HEAD_MAX, TAG_MAX = 30, 36, 18     -- characters: a row's value, the card's line, a name over a head
-- colours: via.Color.rgba is 0xAABBGGRR (the menu's own rows: 0xFFFAF5F0 selected, 0xFF968C82 not)
local WHITE, DIM, GOLD, GREEN = 0xFFFAF5F0, 0xFF968C82, 0xFF7FC8E8, 0xFF8CE696
local FONT_MENU, FONT_TEXT = 2, 0      -- the menu's condensed font; the plain one (the menu's hint line)

coop8_lobbyui_data = coop8_lobbyui_data or {}
local D = coop8_lobbyui_data           -- kept across a reload: D.last = { main, bg, fg, fade } addresses of what was up
local U = nil                          -- this copy's elements: { main_addr, bg, fg, fade, ... }
local PNG = D.png or {}                -- the view pictures (made once, kept for good)
D.png = PNG
local ST = { ready = nil, t_on = nil, t_flash = nil, was = false, flash = nil }
-- D.flash = { main, addr }: the black rect a change of view fades from while the lobby is NOT up (taken off by address)

-- Elements taken off the menu are kept (their references held) for KEEP_S more: an element let go in the frame it
-- was made or taken off crashed the game a little later, in unrelated code (bot B 2026-12-21: made and taken off 200
-- times in one frame, the game crashed within two tries, twice; with this, see t_lobbyui). The list is kept across a
-- reload, which would let go of everything this copy holds at once.
local KEEP_S = 2.0
D.kept = D.kept or {}                  -- { { t, list } ... }
local function keep(list)
    if list and #list > 0 then D.kept[#D.kept + 1] = { t = os.clock(), list = list } end
end
local function keep_step(now)          -- (one batch a frame)
    local k = D.kept[1]
    if k and now - k.t > KEEP_S then table.remove(D.kept, 1) end
end

local SIZE_T, COLOR_T
local function size(w, h)
    SIZE_T = SIZE_T or sdk.find_type_definition("via.Size")
    local v = ValueType.new(SIZE_T)
    v:set_field("w", w + 0.0) v:set_field("h", h + 0.0)
    return v
end
local function color(rgba)
    COLOR_T = COLOR_T or sdk.find_type_definition("via.Color")
    local v = ValueType.new(COLOR_T)
    v:set_field("rgba", rgba)
    return v
end
local function alpha(rgba, a) return (math.floor(math.max(0, math.min(1, a)) * 255 + 0.5) << 24) | (rgba & 0xFFFFFF) end
local function pos(o, x, y) pcall(o.call, o, "set_Position", Vector3f.new(x + 0.0, y + 0.0, 0.0)) end
local function show(o, on) pcall(o.call, o, "set_Visible", on == true) end

local function child(x, name)
    local k = x and safe(x.call, x, "get_Child")
    local n = 0
    while k and n < 60 and safe(k.call, k, "get_Name") ~= name do k = safe(k.call, k, "get_Next") n = n + 1 end
    return k
end
local function children(x)
    local t = {}
    local k = x and safe(x.call, x, "get_Child")
    while k and #t < 80 do t[#t + 1] = k k = safe(k.call, k, "get_Next") end
    return t
end
local function has_child(x, addr)
    for _, k in ipairs(children(x)) do if k:get_address() == addr then return k end end
    return nil
end
local function main_panel()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIMainMenu")
    local gui = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.gui.GUI"))
    return child(gui and safe(gui.call, gui, "get_View"), "main")
end

-- The names the menu has, to lend: name -> pointer, in the order found (the deepest, least looked-up ones first: the
-- logo's letters).
local function donors(main)
    local by, order = {}, {}
    local function walk(x, d)
        local nm = safe(x.call, x, "get_Name")
        if type(nm) == "string" and nm ~= "" and not by[nm] then
            local p = safe(x.read_qword, x, NAME_AT)
            if p and p ~= 0 then by[nm] = p order[#order + 1] = { name = nm, depth = d } end
        end
        if d < 8 then for _, k in ipairs(children(x)) do walk(k, d + 1) end end
    end
    walk(main, 0)
    table.sort(order, function(a, b) if a.depth ~= b.depth then return a.depth > b.depth end return a.name < b.name end)
    return by, order
end
-- a new element of type tn under parent, with a name none of its siblings has; nil and why if it can't be
local function make(B, tn, parent)
    local key = parent:get_address()
    local used = B.used[key]
    if not used then
        used = {}
        for _, k in ipairs(children(parent)) do used[tostring(safe(k.call, k, "get_Name"))] = true end
        B.used[key] = used
    end
    local nm = nil
    for _, d in ipairs(B.order) do if not used[d.name] then nm = d.name break end end
    if not nm then return nil, "no name left" end
    local o = sdk.create_instance(tn)
    if not o then return nil, "no " .. tn end
    o = o:add_ref()
    B.all[#B.all + 1] = o
    local old = safe(o.read_qword, o, NAME_AT)
    if not old or not pcall(o.write_qword, o, NAME_AT, B.by[nm]) then return nil, "name not writable" end
    if safe(o.call, o, "get_Name") ~= nm then
        pcall(o.write_qword, o, NAME_AT, old)       -- (not where the name is, in this game: the object is dropped unused)
        return nil, "name not kept"
    end
    used[nm] = true
    if safe(parent.call, parent, "addChild", o) ~= true or not safe(o.call, o, "get_Parent") then return nil, "refused as " .. nm end
    B.made[#B.made + 1] = o
    return o
end
local function rect(B, parent, x, y, w, h, c1, c2, kind)
    local r, why = make(B, "via.gui.Rect", parent)
    if not r then return nil, why end
    pcall(r.call, r, "set_Size", size(w, h))
    pos(r, x, y)
    if c2 then
        pcall(r.call, r, "set_ColorType", kind == "v" and 1 or 2)
        if kind == "v" then
            pcall(r.call, r, "set_ColorTop", color(c1)) pcall(r.call, r, "set_ColorBottom", color(c2))
        else
            pcall(r.call, r, "set_ColorLeft", color(c1)) pcall(r.call, r, "set_ColorRight", color(c2))
        end
    else
        pcall(r.call, r, "set_ColorType", 0)
        pcall(r.call, r, "set_Color", color(c1))
    end
    show(r, true)
    return r
end
-- o: { x, y, w, h, fs, col, slot, align = "l" | "r" | "c", space }; align "c": x, y is the middle
local function text(B, parent, o)
    local t, why = make(B, "via.gui.Text", parent)
    if not t then return nil, why end
    -- the rows' glow and shadow, value by value. (NOT copyProperties: a:copyProperties(b) writes a's properties ONTO
    -- b, so the first version reset one of the game's rows to a new text's plain look at every build: bot B
    -- 2026-12-21, t_lobbyui's "rows keep their style". The game's elements are only ever read here.)
    for _, v in ipairs(B.style or {}) do pcall(t.call, t, v[1], v[2]) end
    local a = o.align == "r" and 6 or o.align == "c" and 5 or 4
    pcall(t.call, t, "set_Message", "")
    pcall(t.call, t, "set_ColorType", 0)
    pcall(t.call, t, "set_FontSlot", o.slot or FONT_MENU)
    pcall(t.call, t, "set_FontSize", size(o.fs, o.fs))
    pcall(t.call, t, "set_RegionSize", size(o.w, o.h))
    pcall(t.call, t, "set_ControlPoint", o.align == "c" and 5 or 0)
    pcall(t.call, t, "set_PageAlignment", a)
    pcall(t.call, t, "set_LetterAlignment", a)
    pcall(t.call, t, "set_LetterSpace", (o.space or 0) + 0.0)
    pcall(t.call, t, "set_Color", color(o.col or WHITE))
    pos(t, o.x, o.y)
    show(t, true)
    return { t = t, msg = "", col = o.col or WHITE, fs = o.fs }
end
-- a text's glow and shadow, read off it for text()
local function style_of(t)
    local out = {}
    for _, k in ipairs({ "GlowColor", "GlowStrength", "GlowBlurSize", "GlowInner", "GlowKnockout", "GlowEnable",
        "ShadowColor", "ShadowStrength", "ShadowBlurSize", "ShadowDistance", "ShadowDistanceZ", "ShadowRotation", "ShadowEnable" }) do
        local v = safe(t.call, t, "get_" .. k)
        if v ~= nil then out[#out + 1] = { "set_" .. k, v } end
    end
    return out
end
local function font_size(e, fs)
    if e and e.fs ~= fs then e.fs = fs pcall(e.t.call, e.t, "set_FontSize", size(fs, fs)) end
end
-- A text for the game's GUI: no < > (its messages read them as tags) or control characters (a Steam name can
-- hold anything), max characters at most, "..." after a cut
local function clean(s, max)
    s = (tostring(s or ""):gsub("[<>%c]", ""))
    local n = utf8.len(s)
    if not n then s = (s:gsub("[\128-\255]", "")) n = #s end      -- (not UTF-8: its plain letters)
    if max and n > max then s = s:sub(1, utf8.offset(s, max + 1) - 1) .. "..." end
    return s
end
local function say(e, msg, col)
    if not e then return end
    msg = clean(msg)
    if e.msg ~= msg then e.msg = msg pcall(e.t.call, e.t, "set_Message", msg) end
    if col and e.col ~= col then e.col = col pcall(e.t.call, e.t, "set_Color", color(col)) end
end

-- for the mod's other parts of the game's screens (coop8_results.lua)
coop8_ui_kit = { child = child, donors = donors, text = text, say = say, clean = clean, keep = keep, style_of = style_of }

-- the picture for a view, made once from its file (nil if the file is missing)
local function png_texture(view)
    if PNG[view] ~= nil then return PNG[view] or nil end
    PNG[view] = false
    local f = io.open("coop8/view_" .. view .. ".png", "rb")
    local data = f and f:read("a")
    if f then f:close() end
    if not data or #data < 8 then log("no picture for the " .. view .. " view (reframework/data/coop8)") return nil end
    local arr = sdk.create_managed_array("System.Byte", #data)
    if not arr then return nil end
    arr = arr:add_ref()
    for i = 1, #data do arr[i - 1] = data:byte(i) end
    local p = safe(function() return sdk.find_type_definition("via.gui.png"):get_method("createPngTexture"):call(nil, arr) end)
    local kept = p and safe(p.add_ref_permanent, p)
    if kept then PNG[view] = kept return kept end
    return nil
end

-- The chapter's picture: the game's own loading screens, from the player's own game ("017": the story's, "r005": Shadows of Rose's)
function coop8_lobbyui_pic_path(id)
    local r, d = tostring(id or ""):match("^(r?)(%d%d%d)$")
    local n = tonumber(d)
    if not n or n < 1 then return nil end
    if r == "" and n <= 20 then return "GUI/ui0220/tex/ui0220_" .. d .. "_IM.tex" end
    return r == "r" and n <= 12 and "_GE/GUI/ui18220/tex/ui18220_" .. d .. "_IM.tex" or nil
end
local function game_texture(id)
    if id:sub(1, 1) == "r" and not (coop8_rose_owned and safe(coop8_rose_owned) == true) then return nil end    -- (the DLC's)
    local key = "pic " .. id
    if PNG[key] ~= nil then return PNG[key] or nil end
    PNG[key] = false
    local path = coop8_lobbyui_pic_path(id)
    local res = path and safe(sdk.create_resource, "via.render.TextureResource", path)
    if not res then log("no picture " .. id) return nil end
    res = res:add_ref()
    local h = safe(res.create_holder, res, "via.render.TextureResourceHolder")
    PNG[key] = h and safe(h.add_ref_permanent, h) or false
    return PNG[key] or nil
end
coop8_lobbyui_picture = game_texture

-- Taking it off: only while the panel it hangs in is still the one shown and still holds it (a GUI gone with the menu
-- took everything along).
local function remove_at(main, bgp, last)
    if not (main and last and last.main == main:get_address()) then return end
    local fade = last.fade and has_child(main, last.fade)
    local fg = last.fg and has_child(main, last.fg)
    local bg = last.bg and bgp and has_child(bgp, last.bg)
    local off = {}
    for _, c in ipairs({ fade, fg, bg }) do
        if c then
            local kids = children(c)
            for i = #kids, 1, -1 do
                for _, kk in ipairs(children(kids[i])) do off[#off + 1] = kk pcall(kk.call, kk, "remove") end
                off[#off + 1] = kids[i]
                pcall(kids[i].call, kids[i], "remove")
            end
            off[#off + 1] = c
            pcall(c.call, c, "remove")
        end
    end
    keep(off)
    keep(D.all)
    D.all = nil
end
-- The menu's GUI is 1920 x 1080 in the middle of the screen: on a wider (or taller) one there is more beside it.
local WIDE = 960
local function black(B, main) return rect(B, main, -WIDE, -540, 1920 + 2 * WIDE, 2160, 0xFF000000, nil, nil) end
local function flash_rect(main)
    local f = D.flash
    return f and main and f.main == main:get_address() and has_child(main, f.addr) or nil
end
local function flash_off(main)
    local r = flash_rect(main)
    if r then pcall(r.call, r, "remove") keep({ r }) end
    D.flash = nil
end
local function destroy()
    local main = safe(main_panel)
    if D.last then remove_at(main, child(main, "c_bg_main"), D.last) end
    D.last, U = nil, nil
end

local function build(main)
    local bgp = child(main, "c_bg_main")
    local lay = child(main, "c_layout")
    local sl = child(lay, "sl_list")
    if not (bgp and sl) then return nil, "the menu's panels not found" end
    local B = { used = {}, made = {}, all = {} }
    B.by, B.order = donors(main)
    if #B.order < 30 then return nil, "too few names to lend (" .. #B.order .. ")" end
    for _, row in ipairs(children(sl)) do       -- (a row drawn as the menu draws them: shadow and glow on)
        local t = child(row, "m_name")
        if t and safe(t.call, t, "get_GlowEnable") == true and safe(t.call, t, "get_ShadowEnable") == true then
            B.style = style_of(t)
            break
        end
    end
    local u = { main_addr = main:get_address(), lab = {}, val = {}, sep = {}, tag = {} }
    local function fail(why)
        for i = #B.made, 1, -1 do pcall(B.made[i].call, B.made[i], "remove") end
        keep(B.all)
        return nil, why
    end
    local why
    -- behind the list: the dark side, the dark foot and head, the card's back
    u.bg, why = make(B, "via.gui.Control", bgp)
    if not u.bg then return fail("back: " .. tostring(why)) end
    local back = {
        { 0, 0, 1180, 1080, 0xF2000000, 0x00000000, "h" },
        { 0, 0, 640, 1080, 0x99000000, 0x00000000, "h" },
        { -WIDE, 0, 1920 + 2 * WIDE, 170, 0x99000000, 0x00000000, "v" },
        { -WIDE, 830, 1920 + 2 * WIDE, 250, 0x00000000, 0xCC000000, "v" },
        { -WIDE, 0, WIDE, 1080, 0xF9000000, nil, nil },              -- (the dark side, on past 16:9)
        { X0 - 26, CARD_Y, COLW + 52, CARD_H, 0x99000000, 0x40000000, "h" },
        { X0 - 26, CARD_Y, 3, CARD_H, GOLD, nil, nil },
    }
    for _, b in ipairs(back) do
        local r, w = rect(B, u.bg, b[1], b[2], b[3], b[4], b[5], b[6], b[7])
        if not r then return fail("back rect: " .. tostring(w)) end
    end
    -- over it: the column
    u.fg, why = make(B, "via.gui.Control", main)
    if not u.fg then return fail("front: " .. tostring(why)) end
    -- (what is drawn over what goes by Priority, a panel's for all it holds: the menu's rows have 2 and 3, the rest 0;
    -- at 0 our texts were under our own dark side, bot B)
    pcall(u.fg.call, u.fg, "set_Priority", PRI_FRONT)
    local function T(o) local e, w = text(B, u.fg, o) if not e then why = w end return e end
    local function R(...) local r, w = rect(B, u.fg, ...) if not r then why = w end return r end
    u.title = T({ x = X0 - 2, y = TITLE_Y, w = 900, h = 76, fs = 60, col = WHITE, space = 1 })
    u.rule1 = R(X0, RULE1_Y, COLW, 2, 0xB4FAF5F0, 0x00FAF5F0, "h")
    for i = 1, ROWS do
        local y = ROW_Y + (i - 1) * ROW_STEP
        u.lab[i] = T({ x = X0, y = y, w = COLW, h = ROW_STEP, fs = 24, col = DIM, space = 1 })
        u.val[i] = T({ x = X0, y = y, w = COLW, h = ROW_STEP, fs = 24, col = WHITE, align = "r" })
    end
    u.rule2 = R(X0, RULE2_Y, COLW, 1, 0x50FAF5F0, 0x00FAF5F0, "h")
    for i = 1, LIST_ROWS do
        u.sep[i] = R(X0, LIST_Y + 25 + (i - 1) * LIST_STEP, COLW, 1, 0x26FAF5F0, 0x00FAF5F0, "h")
    end
    u.cap = T({ x = X0, y = CARD_Y + 18, w = COLW, h = 28, fs = 18, col = GOLD, space = 2 })
    u.head = T({ x = X0, y = CARD_Y + 50, w = COLW + 20, h = 56, fs = 40, col = WHITE })
    u.sub = T({ x = X0, y = CARD_Y + 110, w = COLW, h = 56, fs = 20, col = DIM, slot = FONT_TEXT })
    local pg, wp = make(B, "via.gui.Control", u.fg)
    if not pg then return fail("picture: " .. tostring(wp)) end
    u.pic = { g = pg }
    pos(pg, PIC_X, PIC_Y)
    -- (a new element goes in front of its panel's list, and that is drawn first: what lies over another needs a Priority)
    local function over(e, n) if e then pcall(e.call, e, "set_Priority", n) end return e end
    if not rect(B, pg, -2, -2, PIC_W + 4, PIC_H + 4, 0x60FAF5F0) then why = "picture frame" end
    u.pic.t, wp = make(B, "via.gui.Texture", pg)
    if u.pic.t then
        pcall(u.pic.t.call, u.pic.t, "set_ControlPoint", 0)
        pcall(u.pic.t.call, u.pic.t, "set_Size", size(PIC_W, PIC_H))
        pos(u.pic.t, 0, 0)
        over(u.pic.t, 1)
        pcall(u.pic.t.call, u.pic.t, "set_UVType", 1)             -- (all of the picture: a new element shows none of it)
        for k, v in pairs({ UVU = 0.0, UVV = 0.0, UVW = 1.0, UVH = 1.0 }) do pcall(u.pic.t.call, u.pic.t, "set_" .. k, v) end
        show(u.pic.t, true)
    else why = wp end
    if not over(rect(B, pg, 0, PIC_H - 84, PIC_W, 84, 0x00000000, 0xE0000000, "v"), 2) then why = "picture foot" end
    u.pic.cap, wp = text(B, pg, { x = 14, y = PIC_H - 38, w = PIC_W - 28, h = 32, fs = 22, col = WHITE, space = 1 }) why = why or wp
    u.pic.note, wp = text(B, pg, { x = 14, y = PIC_H - 60, w = PIC_W - 28, h = 24, fs = 15, col = GOLD, space = 1 }) why = why or wp
    over(u.pic.cap and u.pic.cap.t, 3) over(u.pic.note and u.pic.note.t, 3)
    show(pg, false)
    if why then return fail("column: " .. tostring(why)) end
    for i = 1, TAGS do
        local g, w = make(B, "via.gui.Control", u.fg)
        if not g then return fail("tag: " .. tostring(w)) end
        local tag = { g = g, view = nil, shown = nil }
        local e1, w1 = text(B, g, { x = 0, y = -44, w = 520, h = 38, fs = 28, col = WHITE, align = "c", space = 1 })
        local e2, w2 = text(B, g, { x = 0, y = -14, w = 520, h = 28, fs = 20, col = DIM, align = "c", space = 2 })
        local ic, w3 = make(B, "via.gui.Texture", g)
        if not (e1 and e2 and ic) then return fail("tag parts: " .. tostring(w1 or w2 or w3)) end
        pcall(ic.call, ic, "set_ControlPoint", 5)
        pcall(ic.call, ic, "set_Size", size(0, 0))
        tag.name, tag.status, tag.icon, tag.icon_size = e1, e2, ic, 0
        show(g, false)
        u.tag[i] = tag
    end
    -- over everything: the black a change of view fades from
    u.fade, why = black(B, main)
    if not u.fade then return fail("fade: " .. tostring(why)) end
    pcall(u.fade.call, u.fade, "set_Priority", PRI_FADE)
    D.last = { main = u.main_addr, bg = u.bg:get_address(), fg = u.fg:get_address(), fade = u.fade:get_address() }
    u.bgp_addr = bgp:get_address()
    u.all = B.all
    D.all = B.all                       -- (held past a reload)
    return u
end

-- What it says: coop8_lobby_info() (coop8_lobby.lua), or the tests' table
local function model()
    if type(coop8_lobbyui_model) == "table" then return coop8_lobbyui_model end
    local info = coop8_lobby_info and safe(coop8_lobby_info)
    return type(info) == "table" and info or {}
end
local function fill_pic(u, p)
    local P = u.pic
    if p and P.id ~= p.id then
        local h = game_texture(p.id)
        P.id = h and pcall(P.t.call, P.t, "setTexture", h) and p.id or nil
    end
    local on = p ~= nil and P.id == p.id
    if P.on ~= on then P.on = on show(P.g, on) end
    if on then say(P.cap, string.upper(tostring(p.cap or ""))) say(P.note, string.upper(tostring(p.note or ""))) end
end
local function fill(u, m, list_rows)
    fill_pic(u, m.pic)
    say(u.title, string.upper(tostring(m.title or "Co-op lobby")))
    local rows = m.rows or {}
    for i = 1, ROWS do
        local r = rows[i]
        say(u.lab[i], r and string.upper(tostring(r.label or "")) or "")
        say(u.val[i], r and string.upper(clean(r.value, VALUE_MAX)) or "", r and r.gold and GOLD or WHITE)
    end
    for i = 1, LIST_ROWS do
        local on = i <= (list_rows or 0)
        if u.sep_on == nil or u.sep_on[i] ~= on then show(u.sep[i], on) end
        u.sep_on = u.sep_on or {}
        u.sep_on[i] = on
    end
    local c = m.card or {}
    say(u.cap, string.upper(tostring(c.cap or "")))
    -- (the card is COLW wide: a long line gets a smaller font, a longer one is cut)
    local head = clean(c.head, HEAD_MAX)
    local n = utf8.len(head) or #head
    font_size(u.head, n <= 23 and 40 or n <= 29 and 32 or 26)
    say(u.head, string.upper(head), c.tone == "good" and GREEN or WHITE)
    say(u.sub, tostring(c.sub or ""))
end

local SOFT = 0xFFD2CDC8                 -- "Not ready" over the scene (the rows' dim grey is lost on the snow)
local STATUS_COL = { Host = GOLD, Ready = GREEN }
local function place_tags(u, list)
    local out = {}
    for i = 1, TAGS do
        local tag, w = u.tag[i], list and list[i]
        local on = w ~= nil and w.gx ~= nil
        if tag.shown ~= on then tag.shown = on show(tag.g, on) end
        if on then
            pos(tag.g, w.gx, w.gy)
            local status = w.status and string.upper(w.status) or ""
            say(tag.name, clean(w.name, TAG_MAX))
            say(tag.status, status, STATUS_COL[w.status or ""] or SOFT)
            local p = (w.view == "fps" or w.view == "tps") and png_texture(w.view) or nil
            if p and tag.view ~= w.view then
                if pcall(tag.icon.call, tag.icon, "setPngTexture", p) then tag.view = w.view end
            end
            local want = (p and tag.view == w.view) and (w.hot and ICON_HOT or ICON) or 0
            if tag.icon_size ~= want then tag.icon_size = want pcall(tag.icon.call, tag.icon, "set_Size", size(want, want)) end
            -- left of the status (the menu font's capitals at this size: about 11.5 wide with their spacing)
            local half = #status * 12 / 2
            pos(tag.icon, -(half + 10 + ICON / 2), -14)
            out[i] = { icon = want > 0, x = w.gx - (half + 10 + ICON / 2), y = w.gy - 14, size = want }
        end
    end
    u.tags_now = list
    return out
end
function coop8_lobbyui_tags(list)
    if coop8_lobbyui_gen ~= GEN or not U or not U.visible then return nil end
    local ok, out = pcall(place_tags, U, list or {})
    return ok and out or nil
end
function coop8_lobbyui_ready() return ST.ready end

local function ease(t) t = math.max(0, math.min(1, t)) return 1 - (1 - t) * (1 - t) end
local BUSY_MAX = 1.5                    -- s of black at most while the hall loads
local function list_rows()
    local p = coop8_gamemenu_top and safe(coop8_gamemenu_top, "main")
    local n = p and (p.texts and #p.texts or (p.lines and #p.lines)) or 0
    return math.min(LIST_ROWS, n)
end
local function frame(now)
    keep_step(now)
    local shown = coop8_gamemenu_lobby_shown ~= nil and coop8_gamemenu_lobby_shown() == true
    if shown ~= ST.was then
        ST.was = shown
        ST.t_flash = now                -- the view changes: from black
        if shown then ST.t_on = now end
    end
    -- nothing of ours up and none wanted (all of a game): the menu isn't even looked for
    if not shown and U == nil and D.last == nil and D.flash == nil and not (ST.t_flash and now - ST.t_flash < FADE_FLASH) then
        ST.hall = false
        return
    end
    local main = safe(main_panel)
    -- the castle's hall is loading behind it (coop8_lobbyscene.lua, under a second): black till it is there
    -- (not for long: the keys work under it. A hall slower than BUSY_MAX fades in over the menu's own path)
    if shown and coop8_lobbyscene_busy and safe(coop8_lobbyscene_busy) == true and now - (ST.t_on or now) < BUSY_MAX then ST.t_flash = now end
    local hall = shown and coop8_lobbyscene_place ~= nil and safe(coop8_lobbyscene_place) ~= nil
    if hall and not ST.hall then ST.t_flash = now end
    ST.hall = hall
    -- what a copy before this one left up (a reload), or a look that went
    if D.last and (not U or not shown) then
        if main then remove_at(main, child(main, "c_bg_main"), D.last) end
        D.last, U = nil, nil
    end
    if not main then
        U = nil
        ST.gone = ST.gone or now
        if now - ST.gone > 5 then D.flash = nil end      -- (the menu went, and the black with it)
        return
    end
    ST.gone = nil
    if not shown then
        -- the flash alone, over the game's own menu, then nothing of ours
        if ST.t_flash and now - ST.t_flash < FADE_FLASH then
            local r = flash_rect(main)
            if not r and ST.ready ~= false then
                local B = { used = {}, made = {}, all = {} }
                B.by, B.order = donors(main)
                r = black(B, main)
                keep(B.all)
                if r then pcall(r.call, r, "set_Priority", PRI_FADE) end
                D.flash = r and { main = main:get_address(), addr = r:get_address() } or nil
            end
            if r then pcall(r.call, r, "set_Color", color(alpha(0, 1 - ease((now - ST.t_flash) / FADE_FLASH)))) end
        else
            flash_off(main)
        end
        return
    end
    flash_off(main)
    if U and (U.main_addr ~= main:get_address() or not has_child(main, D.last and D.last.fg or 0)) then U, D.last = nil, nil end
    if not U then
        if ST.failed == main:get_address() then return end
        local u, why = build(main)
        if not u then
            ST.failed, ST.ready = main:get_address(), false
            log("the lobby's screen can't be made in the menu's GUI (" .. tostring(why) .. "): plain text instead")
            return
        end
        U, ST.ready = u, true
        log("the lobby's screen is up (" .. #children(u.fg) .. " elements)")
    end
    -- under another of the game's screens (Options, a question box): nothing of ours
    local visible = not coop8_menu_game_screen or coop8_menu_game_screen(now) == "main"
    if U.visible ~= visible then
        U.visible = visible
        show(U.bg, visible) show(U.fg, visible)
    end
    if not visible then show(U.fade, false) U.fade_on = false return end
    fill(U, model(), list_rows())
    -- in: the column slides and fades in, the black goes
    local t = ease((now - (ST.t_on or -100)) / FADE_IN)
    if U.t ~= t then
        U.t = t
        local cs = safe(U.fg.call, U.fg, "get_ColorScale")
        if cs then cs.w = t pcall(U.fg.call, U.fg, "set_ColorScale", cs) pcall(U.bg.call, U.bg, "set_ColorScale", cs) end
        pos(U.fg, -36 * (1 - t), 0)
    end
    local f = 1 - ease((now - (ST.t_flash or -100)) / FADE_FLASH)
    local fade_on = f > 0.004
    if fade_on then pcall(U.fade.call, U.fade, "set_Color", color(alpha(0, f))) end
    if U.fade_on ~= fade_on then U.fade_on = fade_on show(U.fade, fade_on) end
end

function coop8_lobbyui_state()
    local out = { built = U ~= nil, visible = U ~= nil and U.visible == true, ready = ST.ready, rows = {}, tags = {} }
    local main = safe(main_panel)
    local bgp = main and child(main, "c_bg_main")
    out.children, out.bg_children = main and #children(main) or 0, bgp and #children(bgp) or 0
    if not U then return out end
    out.title = U.title.msg
    for i = 1, ROWS do if U.lab[i].msg ~= "" or U.val[i].msg ~= "" then out.rows[#out.rows + 1] = { label = U.lab[i].msg, value = U.val[i].msg } end end
    out.pic = U.pic.on and { x = PIC_X, y = PIC_Y, w = PIC_W, h = PIC_H, id = U.pic.id, cap = U.pic.cap.msg, note = U.pic.note.msg } or nil
    out.card = { cap = U.cap.msg, head = U.head.msg, sub = U.sub.msg }
    for i = 1, TAGS do
        local tag = U.tag[i]
        if tag.shown then
            local p = safe(tag.g.call, tag.g, "get_Position")
            out.tags[#out.tags + 1] = { slot = i, name = tag.name.msg, status = tag.status.msg, view = tag.view, icon = tag.icon_size > 0, x = p and p.x, y = p and p.y }
        end
    end
    local seps = 0
    for i = 1, LIST_ROWS do if U.sep_on and U.sep_on[i] then seps = seps + 1 end end
    out.seps = seps
    out.fade = U.fade_on == true
    out.t = U.t
    out.in_gui = main ~= nil and has_child(main, D.last and D.last.fg or 0) ~= nil
    local t = U.title.t
    out.font = safe(t.call, t, "get_FontSlot")
    out.title_text = safe(t.call, t, "get_Message")
    return out
end
-- (tests, and a reload: everything of ours off the menu at once)
function coop8_lobbyui_clear()
    flash_off(safe(main_panel))
    destroy()
end
coop8_lobbyui_clear()
pcall(re.on_script_reset, function() if coop8_lobbyui_gen == GEN then pcall(coop8_lobbyui_clear) end end)
-- (tests) made and taken off n times in one go, while the lobby isn't up: how many times it was made
function coop8_lobbyui_cycle(n)
    local main = safe(main_panel)
    if coop8_lobbyui_gen ~= GEN or U or not main then return 0 end
    local made = 0
    for _ = 1, n do
        local u = build(main)
        if not u then break end
        made = made + 1
        remove_at(main, child(main, "c_bg_main"), D.last)
        D.last = nil
    end
    return made
end

re.on_frame(function()
    if coop8_lobbyui_gen ~= GEN then return end
    local ok, err = pcall(frame, os.clock())
    if not ok and os.clock() - (ST.err_t or -100) > 10 then ST.err_t = os.clock() log("frame error: " .. tostring(err)) end
end)

log("loaded (generation " .. GEN .. ")")
