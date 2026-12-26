-- coop8_marker.lua: village-coop, the friend marker (v0.5, 2026-11-30): where your friend is, how far, and how they
-- are: over their head, once they're FAR m away or more (or while they're down), and only while they're on the
-- screen. The co-op menu's "Friend marker" setting: When far (that), Always (near too), Off.
-- Owner, 2026-11-30: "a little too big ... more minimalistic and fit the re8 style", then "make the marker stationary
-- above the friends head instead of constantly taking up space on a persons screen": nothing at the screen's edges,
-- and a steady height over them (their head's height, eased: no bobbing as they walk or crouch). Village's own HUD is
-- small off-white type with a soft shadow, thin shapes, red only for danger. So: a small chevron over the friend,
-- tinted by their health (off-white, amber under 60 percent, red under 30), the distance in small grey type over it;
-- their name and a hairline of their health only while you look their way (the chevron near the middle of the screen);
-- down: the chevron red and breathing, "DOWN" with the distance.
-- The name: the session's other player, or the Steam friend we're linked to (Steam's names, shown on this screen only,
-- never written or sent), else the character your friend picked (COOP8_LOOKS), else "Your friend". Hidden in
-- cutscenes, loading screens, the game's menus, the co-op menu, and with the setting Off. Drawn with REFramework's
-- draw functions over the game; nothing from the game is changed.
local GEN = (coop8_marker_gen or 0) + 1
coop8_marker_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_marker] " .. tostring(msg)) end end

local FAR = 10.0                 -- m: nearer than this, no marker (they're right there)
local EDGE = 40                  -- px: a marker this near the screen's edge isn't drawn (at 1080 lines)
local HEAD_UP = 0.32             -- m over the head joint (or 1.95 m over the feet without a drawn body)
local EASE = 0.08                -- share of the way to the head's height the marker moves each frame
local LOOK_GUI = 0.25            -- s between looks at the game's menus
local CENTER_X, CENTER_Y = 0.14, 0.22  -- the name shows while the chevron is this near the middle (share of the screen)
-- 0xAABBGGRR
local C = { text = 0xE6F2F2F2, dim = 0xB4C4C4C4, amber = 0xE650B4F0, red = 0xF03C3CDC, shade = 0x90000000, track = 0x40FFFFFF }

local K = { gui_t = -100, gui_open = false, fonts = nil, shown = false, err_t = -100 }
coop8_marker = K

local function player_pos()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local p = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    return p and safe(function() return p:call("get_Transform"):call("get_Position") end)
end
-- the game's map screen (app.GUIMap on the GameObject "GUIMap", kept hidden when closed), drawn now or nil
local function map_screen()
    local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIMap")
    if not (go and safe(go.call, go, "get_DrawSelf") == true) then return nil end
    return safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.GUIMap"))
end
-- one of the game's screens over the play: anything holding the GUI manager's exclusive list (the typewriter's save
-- screen, bot B 2026-11-30: exclusiveArrayLastIndex 1, its entry app.GUISaveLoad; 0 in play), and the pause menu,
-- the inventory, the shop, the map (K.map: its GUIMap)
local function game_menu_open(now)
    if now - K.gui_t < LOOK_GUI and now >= K.gui_t then return K.gui_open end
    K.gui_t = now
    local open = false
    local gm = sdk.get_managed_singleton("app.GUIManager")
    local ex = gm and safe(gm.get_field, gm, "exclusiveArrayLastIndex")
    if type(ex) == "number" and ex > 0 then open = true end
    if gm and (safe(gm.call, gm, "isShowingGUIInventory") == true or safe(gm.call, gm, "isShowingGUIShop") == true) then open = true end
    K.map = map_screen()
    if K.map then open = true end
    if not open then
        local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "GUIPause")
        if go and safe(go.call, go, "get_DrawSelf") == true then open = true end
    end
    K.gui_open = open
    return open
end
-- a direct link (Join a friend): the linked Steam friend's name, from the "peerName=" line CoopNet writes into
-- coopnet_status.txt in Steam mode (CoopNet.cs; "peer=steam:<id>" beside it), read every NAME_EVERY s; only shown on
-- this screen
local NAME_EVERY = 5.0
local function linked_friend_name(now)
    if K.name_t and now - K.name_t < NAME_EVERY and now >= K.name_t then return K.name end
    K.name_t, K.name = now, nil
    local st = "\n" .. (safe(fs.read, "coopnet_status.txt") or "")
    if not st:find("\nmode=steam", 1, true) then return nil end
    local name = st:match("\npeerName=([^\r\n]*)")
    if name and name ~= "" and name ~= "-" then K.name = name end
    return K.name
end
local function friend_name(now)
    local s = coop8_session and safe(coop8_session)
    -- (parties of up to 4, 2026-12-22: the member who is in this friend's slot)
    local id = coop8_slot_ids and coop8_slot_ids[coop8_slot]
    for _, m in ipairs(id and s and s.members_list or {}) do
        if m.id == id and m.name and m.name ~= "" and m.name ~= "-" then return m.name end
    end
    if coop8_slot and coop8_slot > 1 then s = nil end
    if s and s.state == "hosting" and s.peer_name and s.peer_name ~= "-" then return s.peer_name end
    if s and s.state == "joined" and s.owner_name and s.owner_name ~= "-" then return s.owner_name end
    local steam = (coop8_slot or 1) == 1 and linked_friend_name(now)
    if steam then return steam end
    local key = coop8_ghost_friend_look and safe(coop8_ghost_friend_look)
    local c = key and key ~= "ethan" and coop8_look_by_key and safe(coop8_look_by_key, key)
    if c and c.name then return c.name end
    return "Your friend"
end
-- friend k's own name as far as it's known, for a list of the players
function coop8_friend_full_name(k)
    local was = coop8_use and coop8_use(k or coop8_slot)
    local ok, n = pcall(friend_name, os.clock())
    if was then coop8_use(was) end
    return ok and n or "Your friend"
end
-- friend k's name, for the other scripts' words (one friend: "your friend", as they always said)
function coop8_friend_name(k)
    if not (coop8_many_friends and coop8_many_friends()) then return "your friend" end
    local was = coop8_use(k or coop8_slot)
    local ok, n = pcall(friend_name, os.clock())
    coop8_use(was)
    return ok and n or "your friend"
end
local function any_friend(f, ...) if coop8_any_friend then return (coop8_any_friend(f, ...)) end return f(...) end
local function each_friend(f, ...) if coop8_each_friend then return coop8_each_friend(f, ...) end return f(...) end
-- why it isn't drawn now (nil: it is drawn)
function coop8_marker_hidden_why(now)
    now = now or os.clock()
    if coop8_marker_show == false then return "off" end
    if not (coop8_friend_pos and any_friend(coop8_friend_pos, now)) then return "no friend" end
    if coop8_in_play and not coop8_in_play() then return "not in play" end
    if coop8_cutscene_running and coop8_cutscene_running(now) then return "cutscene" end
    if coop8_menu_state and coop8_menu_state.open then return "co-op menu" end
    if game_menu_open(now) then return "game menu" end
    return nil
end

-- where to draw it: { x, y, dist = m, down = bool } in screen pixels, or nil (near, or not on the screen)
local function place(now, W, H)
    local s = coop8_friend_pos(now)
    local feet, head = nil, nil
    if coop8_ghost_where then feet, head = coop8_ghost_where() end
    feet = feet or { x = s.px, y = s.py, z = s.pz }
    -- a steady height over their feet: their head's (while their body shows), eased
    local want = head and math.max(1.2, math.min(2.6, head.y - feet.y + HEAD_UP)) or 1.95
    K.hhs = K.hhs or {}
    local slot = coop8_slot or 1
    local hh = K.hhs[slot] and (K.hhs[slot] + (want - K.hhs[slot]) * EASE) or want
    K.hhs[slot] = hh
    local top = Vector3f.new(feet.x, feet.y + hh, feet.z)
    local me = player_pos()
    local dist = me and math.sqrt((feet.x - me.x) ^ 2 + (feet.y - me.y) ^ 2 + (feet.z - me.z) ^ 2) or 0
    local down = coop8_revive ~= nil and coop8_revive.friend_down == true
    if dist < FAR and not down and not coop8_marker_always then return nil end      -- with us: no marker, seen or not
    local cam = sdk.get_primary_camera()
    local ct = cam and safe(function() return cam:call("get_GameObject"):call("get_Transform") end)
    local cp = ct and safe(ct.call, ct, "get_Position")
    local cr = ct and safe(ct.call, ct, "get_Rotation")
    if not (cp and cr) then return nil end
    -- the point in the camera's frame (x right, y up, -z ahead): behind us, nothing
    local v = Quaternion.new(cr.w, -cr.x, -cr.y, -cr.z) * Vector3f.new(top.x - cp.x, top.y - cp.y, top.z - cp.z)
    if v.z > -0.05 then return nil end
    local sp = draw.world_to_screen and safe(draw.world_to_screen, top) or nil
    local m = EDGE * H / 1080
    if not sp or sp.x < m or sp.x > W - m or sp.y < m or sp.y > H - m then return nil end      -- off the screen: nothing
    return { x = sp.x, y = sp.y, dist = dist, down = down }
end
coop8_marker_place, coop8_marker_name = place, friend_name        -- (for the tests)

-- two small sizes of REFramework's own font (the game's isn't ours to use), made once for this screen height
local function fonts(H)
    if K.fonts ~= nil then return K.fonts end
    K.fonts = false
    if not (imgui and imgui.load_font and imgui.push_font) then return K.fonts end
    local k = math.max(0.75, math.min(2.2, H / 1080))
    local ok1, name = pcall(imgui.load_font, nil, math.max(11, math.floor(15 * k)))
    local ok2, small = pcall(imgui.load_font, nil, math.max(10, math.floor(13 * k)))
    if ok1 and ok2 and name and small then K.fonts = { name = name, small = small, t = os.clock() } end
    return K.fonts
end
local function font(size) return K.fonts and os.clock() - K.fonts.t > 1.0 and K.fonts[size] or nil end
local function text_w(s, size)
    local f = font(size)
    if f and imgui.calc_text_size then
        pcall(imgui.push_font, f)
        local v = safe(imgui.calc_text_size, s)
        pcall(imgui.pop_font)
        if v and v.x then return v.x end
    end
    return #s * (size == "small" and 6 or 7)
end
local function text(s, x, y, col, size)
    local f = font(size)
    if f then pcall(imgui.push_font, f) end
    pcall(draw.text, s, x + 1, y + 1, C.shade)               -- a soft drop shadow, like the game's own type
    pcall(draw.text, s, x, y, col)
    if f then pcall(imgui.pop_font) end
end
local function text_c(s, cx, y, col, size) text(s, cx - text_w(s, size) / 2, y, col, size) end
-- a filled triangle (a quad with its last corner twice)
local function tri(x1, y1, x2, y2, x3, y3, col)
    if not pcall(draw.filled_quad, x1, y1, x2, y2, x3, y3, x3, y3, col) then
        pcall(draw.line, x1, y1, x2, y2, col) pcall(draw.line, x2, y2, x3, y3, col) pcall(draw.line, x3, y3, x1, y1, col)
    end
end
local function with_alpha(col, a) return (math.floor(math.max(0, math.min(1, a)) * 255) << 24) | (col & 0xFFFFFF) end
-- the friend's health (coop8_revive.lua "hp" events), 0..1, or nil when none came lately
local HP_FOR = 20.0
local function friend_health(now)
    local R = coop8_revive
    if not (R and R.friend_hp and R.friend_hp_t) or now - R.friend_hp_t > HP_FOR or now < R.friend_hp_t then return nil end
    return math.max(0, math.min(1, R.friend_hp))
end
coop8_marker_health = friend_health        -- (for the tests)
-- the chevron's colour: off-white, amber when hurt, red in danger or down (down: breathing)
local function tint(hp, down, now)
    if down then return with_alpha(C.red, 0.55 + 0.45 * math.abs(math.sin(now * 3.0))) end
    if hp and hp < 0.3 then return C.red end
    if hp and hp < 0.6 then return C.amber end
    return C.text
end
coop8_marker_tint = tint                   -- (for the tests)

local function frame(now)
    local why = coop8_marker_hidden_why(now)
    if why ~= "game menu" then K.map = nil end        -- (the map's handle is only kept while the map is what hides us)
    if why then K.shown = false return end
    local size = safe(imgui.get_display_size)
    local W, H = size and size.x or 1920, size and size.y or 1080
    fonts(H)
    K.shown = false
    each_friend(coop8_marker_draw_one, now, W, H)
end
function coop8_marker_draw_one(now, W, H)
    local p = coop8_friend_pos(now) and place(now, W, H)
    if not p then return end
    local k = math.max(0.75, H / 1080)
    local hp = friend_health(now)
    local col = tint(hp, p.down, now)
    local d = p.down and string.format("DOWN  %.0f m", p.dist) or string.format("%.0f m", p.dist)
    local dcol = p.down and C.red or C.dim
    local r = 5 * k
    -- over their head: the chevron's tip on the spot, the distance over it, and while we look their way their name
    -- with a hairline of their health
    tri(p.x - r, p.y - r * 1.4, p.x + r, p.y - r * 1.4, p.x, p.y, col)
    text_c(d, p.x, p.y - r * 1.4 - 17 * k, dcol, "small")
    local centred = math.abs(p.x - W / 2) < W * CENTER_X and math.abs(p.y - H / 2) < H * CENTER_Y
    if centred or p.down then
        local ny = p.y - r * 1.4 - 41 * k
        text_c(friend_name(now), p.x, ny, C.text, "name")
        if hp and not p.down then
            local w, hy = 30 * k, ny + 19 * k
            pcall(draw.filled_rect, p.x - w / 2, hy, w, math.max(1, 2 * k), C.track)
            pcall(draw.filled_rect, p.x - w / 2, hy, math.max(1, w * hp), math.max(1, 2 * k), col == C.text and C.text or col)
        end
    end
    p.centred = centred
    K.shown, K.last = true, p
end

-- On the game's map (owner, 2026-11-30: "can you also make a marker for the friend when looking at a map"). The map
-- screen (app.GUIMap) keeps our own icon (its playerIconPanel) where we are on its 1920 x 1080 layout and moves and
-- zooms the map under it. Measured in bot B (2026-11-30, indoors and outdoors): the map's own coordinates are the
-- world's (x, z) x 3.2 (the map data's areaMapBaseScale: its movePosition is -3.2 x our world (x, z) when it is
-- centred on us), and the layout shows them x worldMoveScale (the zoom), so a point d m from us lies d x 3.2 x
-- worldMoveScale layout pixels from our icon (+x right, +z down; checked with bot A in the house 20 m off: its dot on
-- that house). The friend's mark goes there: a small off-white dot with a notch the way they face and their name (red
-- while down); off the map's frame, an arrow at its edge.
local MAP_RECT = { 300, 150, 1620, 920 }     -- the map's own frame on the layout
local MAP_SX, MAP_SZ = 1, 1                    -- world x -> layout x, world z -> layout y (signs)
local function layout_to_screen(W, H, x, y)
    -- the game's 16:9 picture inside REFramework's display (letterboxed or pillarboxed)
    local vw, vh = W, W * 9 / 16
    if vh > H then vh, vw = H, H * 16 / 9 end
    local vx, vy = (W - vw) / 2, (H - vh) / 2
    return vx + x * vw / 1920, vy + y * vh / 1080, vw / 1920
end
-- where the friend is on the map's layout: x, y, whether it was pulled in to the frame's edge, and the way they face
local function map_place(c, s, me)
    local pi = safe(c.call, c, "get_playerIconPanel")
    if not pi or safe(pi.call, pi, "get_Visible") == false then return nil end
    local a = safe(pi.call, pi, "get_GlobalPosition")
    local zoom = safe(c.call, c, "get_worldMoveScale")
    if not (a and zoom and zoom > 0) then return nil end
    local wd = safe(c.call, c, "get_worldData")
    local base = wd and safe(wd.call, wd, "get_areaMapBaseScale")
    if not base or base <= 0 then base = 3.2 end
    local feet = coop8_ghost_where and coop8_ghost_where() or nil
    local fx, fz = (feet and feet.x) or s.px, (feet and feet.z) or s.pz
    local gx, gy = a.x + (fx - me.x) * base * zoom * MAP_SX, a.y + (fz - me.z) * base * zoom * MAP_SZ
    local edge = false
    local x0, y0, x1, y1 = MAP_RECT[1], MAP_RECT[2], MAP_RECT[3], MAP_RECT[4]
    if gx < x0 or gx > x1 or gy < y0 or gy > y1 then
        -- along the line from our icon to them, to the frame's edge
        local dx, dy = gx - a.x, gy - a.y
        local t = 1
        if dx > 0 then t = math.min(t, (x1 - a.x) / dx) elseif dx < 0 then t = math.min(t, (x0 - a.x) / dx) end
        if dy > 0 then t = math.min(t, (y1 - a.y) / dy) elseif dy < 0 then t = math.min(t, (y0 - a.y) / dy) end
        gx, gy, edge = a.x + dx * math.max(0, t), a.y + dy * math.max(0, t), true
    end
    local qx, qy, qz, qw = s.qx or 0, s.qy or 0, s.qz or 0, s.qw or 1
    local hx, hz = 2 * (qx * qz + qw * qy), 1 - 2 * (qx * qx + qy * qy)          -- their facing, on the ground
    return { x = gx, y = gy, edge = edge, hx = hx * MAP_SX, hy = hz * MAP_SZ, ax = a.x, ay = a.y }
end
coop8_marker_map_place = map_place          -- (for the tests)
local function map_frame(now)
    local c = K.map
    if not c or coop8_marker_show == false then return end
    local go = safe(c.call, c, "get_GameObject")
    if not (go and safe(go.call, go, "get_DrawSelf") == true) then return end
    local s = coop8_friend_pos and coop8_friend_pos(now)
    local me = player_pos()
    if not (s and me) then return end
    local m = map_place(c, s, me)
    if not m then K.map_shown = false return end
    local size = safe(imgui.get_display_size)
    local W, H = size and size.x or 1920, size and size.y or 1080
    fonts(H)
    local sx, sy, k = layout_to_screen(W, H, m.x, m.y)
    local ax, ay = layout_to_screen(W, H, m.ax, m.ay)
    k = math.max(k, 0.25)
    local down = coop8_revive ~= nil and coop8_revive.friend_down == true
    local col = tint(friend_health(now), down, now)
    local r = math.max(2, 7 * k)
    if m.edge then
        local dx, dy = sx - ax, sy - ay
        local l = math.sqrt(dx * dx + dy * dy)
        if l < 1e-3 then return end
        local ux, uy = dx / l, dy / l
        local px, py = -uy, ux
        tri(sx + ux * r * 1.6, sy + uy * r * 1.6, sx - ux * r * 0.6 + px * r, sy - uy * r * 0.6 + py * r,
            sx - ux * r * 0.6 - px * r, sy - uy * r * 0.6 - py * r, col)
    else
        local l = math.sqrt(m.hx * m.hx + m.hy * m.hy)
        if l > 1e-3 then                                   -- the notch: the way they face
            local ux, uy = m.hx / l, m.hy / l
            local px, py = -uy, ux
            tri(sx + ux * r * 2.1, sy + uy * r * 2.1, sx + ux * r * 0.7 + px * r * 0.75, sy + uy * r * 0.7 + py * r * 0.75,
                sx + ux * r * 0.7 - px * r * 0.75, sy + uy * r * 0.7 - py * r * 0.75, col)
        end
        if not pcall(draw.filled_circle, sx, sy, r + 1, C.shade, 16) then pcall(draw.filled_rect, sx - r - 1, sy - r - 1, 2 * r + 2, 2 * r + 2, C.shade) end
        if not pcall(draw.filled_circle, sx, sy, r, col, 16) then pcall(draw.filled_rect, sx - r, sy - r, 2 * r, 2 * r, col) end
    end
    text(friend_name(now), sx + r * 2.2 + 3, sy - 7 * math.max(H / 1080, 0.75), down and C.red or C.text, "small")
    K.map_shown, K.map_last = true, { x = sx, y = sy, edge = m.edge }
end

-- Enemies' health (owner 2026-12-19: "a health bar for enemies so we can make sure the health pool is shared and both of
-- our damages are being reflected"; over the enemy, on/off on the Co-op page: coop8_enemy_bars). A thin bar over an
-- enemy (coop8_enemies' list) once its health drops - by either of us: the friend's hits land here as damage - shown
-- BAR_SHOW s after the last drop, then fading out over BAR_FADE s; gone when it dies. In the marker's style: a hairline
-- track, off-white, red under 30 percent. Same hiding as the marker (cutscenes, menus, the co-op menu); behind the
-- camera, off the screen or farther than BAR_RANGE m: nothing.
local BAR_SHOW, BAR_FADE, BAR_LOOK, BAR_RANGE, BAR_UP = 4.0, 1.0, 0.1, 35.0, 0.38
local HEAD_JOINTS = { "Head", "head", "Neck", "Neck_1", "neck_1" }
function coop8_marker_bar_hit(prev, cur) return prev ~= nil and cur ~= nil and cur < prev - 0.01 end
function coop8_marker_bar_alpha(hit_t, now, dead)
    if dead or not hit_t then return 0 end
    local a = now - hit_t
    if a <= BAR_SHOW then return 1 end
    if a >= BAR_SHOW + BAR_FADE then return 0 end
    return 1 - (a - BAR_SHOW) / BAR_FADE
end
K.bars = K.bars or {}
local bar_t = 0
local function bars_look(now)
    if now - bar_t < BAR_LOOK and now >= bar_t then return end
    bar_t = now
    local list = coop8_enemies and coop8_enemies.tracked or {}
    for id, st in pairs(K.bars) do if list[id] == nil or list[id] ~= st.e then K.bars[id] = nil end end
    for id, e in pairs(list) do
        if coop8_alive(e.dc) and e.go then
            local hp = safe(e.dc.call, e.dc, "get_health")
            local st = K.bars[id] or { e = e }
            K.bars[id] = st
            if hp then
                if coop8_marker_bar_hit(st.hp, hp) then st.hit_t = now end
                st.hp, st.max = hp, safe(e.dc.call, e.dc, "get_maxHealth") or st.max
            end
            st.dead = e.dead == true or (hp ~= nil and hp <= 0)
        end
    end
end
-- the enemy's head (a joint by name, looked up once), else its feet + 2 m
local function bar_top(st)
    if not coop8_alive(st.e.go) then return nil end
    local tr = st.tr or safe(function() return st.e.go:call("get_Transform") end)
    st.tr = tr
    if not tr then return nil end
    if st.joint == nil then
        st.joint = false
        for _, n in ipairs(HEAD_JOINTS) do
            local j = safe(tr.call, tr, "getJointByName", n)
            if j then st.joint = j break end
        end
    end
    local p = st.joint and safe(st.joint.call, st.joint, "get_Position")
    if p then return Vector3f.new(p.x, p.y + BAR_UP, p.z) end
    p = safe(tr.call, tr, "get_Position")
    return p and Vector3f.new(p.x, p.y + 2.0, p.z)
end
local function bars_frame(now)
    if coop8_enemy_bars == false then return end
    if coop8_in_play and not coop8_in_play() then return end
    if coop8_cutscene_running and coop8_cutscene_running(now) then return end
    if coop8_menu_state and coop8_menu_state.open then return end
    if game_menu_open(now) then return end
    bars_look(now)
    local cam = sdk.get_primary_camera()
    local ct = cam and safe(function() return cam:call("get_GameObject"):call("get_Transform") end)
    local cp = ct and safe(ct.call, ct, "get_Position")
    local cr = ct and safe(ct.call, ct, "get_Rotation")
    if not (cp and cr) then return end
    local size = safe(imgui.get_display_size)
    local W, H = size and size.x or 1920, size and size.y or 1080
    local k = math.max(0.75, H / 1080)
    local n = 0
    for _, st in pairs(K.bars) do
        local a = coop8_marker_bar_alpha(st.hit_t, now, st.dead)
        if a > 0 and st.hp and st.max and st.max > 0 then
            local top = bar_top(st)
            if top then
                local d = Vector3f.new(top.x - cp.x, top.y - cp.y, top.z - cp.z)
                local v = Quaternion.new(cr.w, -cr.x, -cr.y, -cr.z) * d
                if v.z < -0.05 and d.x * d.x + d.y * d.y + d.z * d.z <= BAR_RANGE * BAR_RANGE then
                    local sp = draw.world_to_screen and safe(draw.world_to_screen, top) or nil
                    if sp and sp.x > 0 and sp.x < W and sp.y > 0 and sp.y < H then
                        local frac = math.max(0, math.min(1, st.hp / st.max))
                        local w, h = 46 * k, math.max(2, 3 * k)
                        local col = frac < 0.3 and C.red or C.text
                        pcall(draw.filled_rect, sp.x - w / 2 - 1, sp.y - 1, w + 2, h + 2, with_alpha(C.shade, a * 0.55))
                        pcall(draw.filled_rect, sp.x - w / 2, sp.y, w, h, with_alpha(C.track, a * 0.25))
                        pcall(draw.filled_rect, sp.x - w / 2, sp.y, math.max(1, w * frac), h, with_alpha(col, a * 0.9))
                        st.drawn_t, n = now, n + 1
                    end
                end
            end
        end
    end
    K.bars_drawn = n
end
coop8_marker_bars_frame = bars_frame          -- (for the tests)

re.on_frame(function()
    if coop8_marker_gen ~= GEN then return end
    local now = os.clock()
    local okb, errb = pcall(bars_frame, now)
    if not okb and now - K.err_t > 10 then K.err_t = now log("enemy bars error: " .. tostring(errb)) end
    local ok, err = pcall(frame, now)
    if not ok and now - K.err_t > 10 then K.err_t = now log("frame error: " .. tostring(err)) end
    if K.map then
        ok, err = pcall(each_friend, map_frame, now)
        if not ok and now - K.err_t > 10 then K.err_t = now log("map error: " .. tostring(err)) end
    else K.map_shown = false end
end)
log("loaded (generation " .. GEN .. ")")
