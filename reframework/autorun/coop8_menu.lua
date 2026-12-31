-- coop8_menu.lua: village-coop's in-game co-op menu. Open and close with F9, in play. Over the game's pause menu or
-- main menu F9 opens their own Co-op page instead, and over the game's other screens nothing (see game_screen).
-- Keys: Up / Down choose, Enter (or Right) does it, Backspace or F9 closes. Mouse isn't used.
-- Controller (Steam Deck and pads): press both sticks in (L3 + R3) to open or close; D-pad Up / Down choose,
-- A (the game's confirm button) does it, B closes.
-- Look: the game's own mood (night, candle-bronze, old blood, bone-white type) drawn with plain shapes; no art
-- from the game is used. Design of the menu from Molded Together's coop_menu.lua (RE7), much smaller.
-- Settings are kept in reframework/data/coop8_menu.json.
-- It never pauses or holds the game: the friend's game runs on regardless.

local GEN = (coop8_menu_gen or 0) + 1
coop8_menu_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_menu] " .. tostring(msg)) end end

local VERSION = "0.8.5"
coop8_version = VERSION      -- (for the other scripts: sent to the friend with every hello, coop8_join.lua)
local OPEN_KEY = 0x78     -- F9
local SETTINGS_FILE = "coop8_menu.json"

-- colours, 0xAABBGGRR
local C = {
    veil = 0xC8050506, panel = 0xF2101112, panel2 = 0xF0161819,
    bronze = 0xFF5E8EAC, bronze_dim = 0x905E8EAC,
    blood = 0xFF1A1A86, blood_hi = 0xD0202098,
    bone = 0xFFCDD9E0, ash = 0xFF7F858A, frost = 0xFFC6B89A, ember = 0xFF4C78D6, red = 0xFF4A4AE0,
}

local M = coop8_menu_state or { open = false, sel = 1, keys = {}, msg = nil, msg_t = -100 }
coop8_menu_state = M
M.open = false

-- Settings ---------------------------------------------------------------------------------------------------------
-- (own_supplies, owner 2026-12-23: "I don't think supplies and items dropped by enemies should be shared amongst players". A new name:
-- every settings file of v0.6.3 and before says shared_supplies = true, the default then, so that one is no longer read.)
local DEFAULTS = { show_body = true, messages = true, own_supplies = true, look = "ethan", marker = "far", world_check = "fix", join_world = "host",
    enemy_bars = true, collision = true, enemies = "more", skip = "anyone",
    split_one = "keyboard", split_two = "pad", split_screen = "stacked", split_fps = 60, split_light = false }      -- (enemies: owner 2026-12-26, Tougher unless picked)
-- the settings a file's table gives (nil: none), the default for whatever it hasn't. Pure.
function coop8_menu_settings_from(t)
    local s = {}
    for k, v in pairs(DEFAULTS) do s[k] = v end
    if type(t) == "table" then for k, v in pairs(t) do if s[k] ~= nil and type(v) == type(s[k]) then s[k] = v end end end
    return s
end
local S = coop8_menu_settings_from(nil)
pcall(function()
    local raw = fs.read(SETTINGS_FILE)
    if not raw or not raw:find("{") then return end      -- first run: no file (or an empty one) yet; json.load_file would log an error
    S = coop8_menu_settings_from(json.load_file(SETTINGS_FILE))
end)
local function save() pcall(json.dump_file, SETTINGS_FILE, S) end
local function apply()
    coop8_ghost_show = S.show_body
    coop8_ui_messages = S.messages
    coop8_share_supplies = not S.own_supplies
    coop8_my_look = S.look                    -- coop8_ghost.lua sends it to the friend
    if S.marker ~= "far" and S.marker ~= "always" and S.marker ~= "off" then S.marker = "far" end
    coop8_marker_show = S.marker ~= "off"     -- coop8_marker.lua
    coop8_marker_always = S.marker == "always"
    coop8_enemy_bars = S.enemy_bars           -- coop8_marker.lua: enemies' health over them
    coop8_press_collide = S.collision         -- coop8_press.lua: players can't walk through each other
    if S.enemies ~= "normal" and S.enemies ~= "much" then S.enemies = "more" end
    if S.skip ~= "all" then S.skip = "anyone" end
    coop8_skip_rule = S.skip                  -- coop8_vote.lua: who has to agree to skip a cutscene, when we host
    coop8_enemy_strength = S.enemies          -- coop8_tough.lua: how strong enemies are when we host
    if S.world_check ~= "fix" and S.world_check ~= "report" and S.world_check ~= "off" then S.world_check = "fix" end
    coop8_world_check = S.world_check         -- coop8_check.lua
    if S.join_world ~= "own" then S.join_world = "host" end
    coop8_join_world = S.join_world           -- coop8_lobby.lua: joining from the main menu
end
apply()
-- Split screen's choices (coop8_lobby.lua's page): { one, two, screen, fps, light }; given new ones it keeps them
function coop8_menu_split(c)
    if c then S.split_one, S.split_two, S.split_screen, S.split_fps, S.split_light = c.one, c.two, c.screen, c.fps, c.light save() end
    local function of(v, a, b, d) return (v == a or v == b or v == d) and v or a end
    local two = of(S.split_two, "pad", "keyboard")
    local one = two == "keyboard" and "pad" or of(S.split_one, "keyboard", "pad")
    return { one = one, two = two, screen = of(S.split_screen, "stacked", "side", "monitors"), fps = math.max(30, math.min(120, math.floor(S.split_fps))), light = S.split_light == true }
end

-- Game -------------------------------------------------------------------------------------------------------------
local function player()
    local p = sdk.get_managed_singleton("app.PropsManager")
    return p and safe(p.get_field, p, "<Player>k__BackingField")
end
local function my_pos()
    local go = player()
    return go and safe(function() return go:call("get_Transform"):call("get_Position") end)
end
local function friend(now) return coop8_friend_pos and coop8_friend_pos(now) or nil end
local function in_scene(now) return coop8_cutscene_running and coop8_cutscene_running(now) or false end
local function say(text) M.msg, M.msg_t = text, os.clock() end

-- The game's own screens. They read the same keys as this menu (Enter, the arrows; the pad's A, B, D-pad), and this
-- menu lets every key through (it never holds the game). Playtest 2026-12-05: opened over the game's pause menu, the
-- Enter that ran "Go to my friend" also decided the pause menu's line under its cursor, Restart, and its question box
-- ("Restart from previous save?") took the next keys: the friend's game restarted (the owner's too, 2026-11-30). So
-- this menu opens only in plain play: F9 (or both sticks in) over the pause menu or the main menu opens that menu's own
-- Co-op page (coop8_pausemenu.lua, coop8_gamemenu.lua), over any other screen it does nothing, and this menu shuts
-- the moment one of the game's screens shows.
-- game_screen(now): "pause" (the pause menu's list, nothing over it), "main" (the main menu, nothing over it),
-- "other" (any other screen: a question box, Options, the inventory, the map, a shop, the save screen...) or nil.
-- Read from the GUIs holding the game's input (GUIManager.exclusiveArray, its first exclusiveArrayLastIndex entries):
-- the pause menu alone is [GUIPauseMenu], with its Options screen over it [GUIPauseMenu, GUIOption] (bot B
-- 2026-12-05), the typewriter's save screen [GUISaveLoad] (2026-11-30), plain play [] - and the screens over the main
-- menu by name. (Not the scene's component list: it reads empty now and then, bots 2026-11-29 and 12-05.)
local SCREEN = { t = -100, v = nil }
local OVER = { "GUIOption", "GUIDifficulty", "GUIPlayerCameraType", "GUISaveLoad", "GUISceneLoading", "GUIBonusMenuGE", "GUIBonusMenu" }
local function drawn_go(sc, name)
    local go = safe(sc.call, sc, "findGameObject(System.String)", name)
    return go ~= nil and safe(go.call, go, "get_DrawSelf") == true, go
end
local function holding(gm)                -- the type names of the GUIs holding the input, in order
    local n = gm and safe(gm.get_field, gm, "exclusiveArrayLastIndex")
    local arr = gm and safe(gm.get_field, gm, "exclusiveArray")
    local out = {}
    if type(n) ~= "number" or not arr then return out end
    for i = 0, math.min(n, 16) - 1 do
        local e = safe(arr.call, arr, "get_Item", i)
        out[#out + 1] = e and safe(function() return e:get_type_definition():get_name() end) or "?"
    end
    return out
end
local function look_screen()
    local sc = safe(sdk.call_native_func, sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    if not sc then return "other" end
    local gm = sdk.get_managed_singleton("app.GUIManager")
    local held = holding(gm)
    local paused, pgo = drawn_go(sc, "GUIPause")
    if paused then
        local pm = safe(pgo.call, pgo, "getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu"))
        if #held > 1 or (held[1] and held[1] ~= "GUIPauseMenu") then return "other" end
        if pm and safe(pm.call, pm, "get_isShowingKeyHelp") == true then return "other" end
        return "pause"
    end
    local over = false
    for _, name in ipairs(OVER) do if drawn_go(sc, name) then over = true break end end
    if drawn_go(sc, "GUIMainMenu") then
        if over or #held > 1 or (held[1] and held[1] ~= "GUIMainMenu") then return "other" end
        return "main"
    end
    if over or #held > 0 then return "other" end
    if gm and (safe(gm.call, gm, "isShowingGUIInventory") == true or safe(gm.call, gm, "isShowingGUIShop") == true) then return "other" end
    if drawn_go(sc, "GUIMap") then return "other" end
    return nil
end
local function game_screen(now)
    if now - SCREEN.t < 0.05 and now >= SCREEN.t then return SCREEN.v end
    SCREEN.t = now
    local ok, v = pcall(look_screen)
    SCREEN.v = (ok and v) or (not ok and "other") or nil
    return SCREEN.v
end
coop8_menu_game_screen = game_screen         -- (for the tests)

local function chapter_name()
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local ch = stm and safe(stm.call, stm, "get_CurrentChapter")
    for name in pairs(coop8_story_flows and coop8_story_flows() or {}) do
        local of = coop8_flow_chapter(name)
        if of then return coop8_chapter_label(of) end
    end
    return ch and tostring(ch):gsub("Chapter", "Chapter "):gsub("_", "-") or "-"
end
local function story_step()
    for name, node in pairs(coop8_story_flows and coop8_story_flows() or {}) do
        if name:match("_Main$") then return tostring(node) end
    end
    return "-"
end

-- Not to a friend who is falling, or who died for real a moment ago (2026-12-15): we would fall or die after them. One
-- who is only down is gone to: that is how they get up. A friend whose health line has come again since is alive.
--   coop8_menu_goto_block(fall, dead_ago, alive_since) -> why not now, or nil. Pure.
local GOTO_FALL, GOTO_DEAD = 4.0, 30          -- m/s downwards (stairs at a run are under 3); s after a real death
function coop8_menu_goto_block(fall, dead_ago, alive_since)
    if fall > GOTO_FALL then return "Your friend is falling - try again in a moment" end
    if dead_ago and dead_ago < GOTO_DEAD and not alive_since then return "Your friend just died - try again in a moment" end
    return nil
end
function coop8_goto_block_now(now)            -- (the join and the story wait on this before their own moves)
    local r = coop8_revive or {}
    local dead_t = r.friend_dead_t
    local alive = dead_t and r.friend_hp_t and r.friend_hp_t > dead_t and (r.friend_hp or 0) > 0 and now - r.friend_hp_t or nil
    return coop8_menu_goto_block(coop8_friend_fall_speed and coop8_friend_fall_speed(now) or 0, dead_t and now - dead_t, alive)
end
local function go_to_friend(now)
    local s = friend(now)
    if not s then say("Your friend isn't connected") return end
    if in_scene(now) then say("Not during a cutscene") return end
    local why = coop8_goto_block_now(now)
    if why then say(why) log("not moved to the friend: " .. why) return end
    local go = player()
    local mc = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.MoveController"))
    if not mc then say("Can't move you right now") return end
    local fx, fz = 2 * (s.qx * s.qz + s.qw * s.qy), 1 - 2 * (s.qx * s.qx + s.qy * s.qy)
    local l = math.sqrt(fx * fx + fz * fz)
    if l < 0.01 then fx, fz, l = 0, 1, 1 end
    local ok = pcall(mc.call, mc, "warp(via.vec3, via.Quaternion)",
        Vector3f.new(s.px - fx / l * 1.5, s.py, s.pz - fz / l * 1.5), Quaternion.new(s.qw, s.qx, s.qy, s.qz))
    say(ok and "You're with your friend" or "Couldn't move you")
    if ok then log("went to the friend") end
    return ok
end
coop8_go_to_friend = go_to_friend          -- coop8_join.lua: a joiner goes to the host's side at the end

-- Join a friend / leave (drop-in, 2026-11-28). CoopNet.cs writes reframework/data/coopnet_friends.txt every 2 s:
-- "<SteamID64>\t<flags>\t<co-op version>\t<name>" for online Steam friends; flags C = runs this mod, I = has you as
-- their co-op friend, L = hosting. Picking one writes "steam <id>" to coopnet_command.txt (CoopNet connects live and
-- keeps it in coopnet_config.json); "steamleave" ends co-op. Who leads after joining: coop8_join.lua.
local function friends_list()
    local out = {}
    local t = fs.read("coopnet_friends.txt")
    for line in (t or ""):gmatch("[^\n]+") do
        local id, flags, ver, name = line:match("^(%d+)\t(%S+)\t(%S+)\t(.*)$")
        if id and (flags:find("C") or flags:find("I")) then
            out[#out + 1] = { id = id, name = name ~= "" and name or id, invites = flags:find("I") ~= nil, ver = ver }
        end
    end
    table.sort(out, function(a, b) if a.invites ~= b.invites then return a.invites end return a.name:lower() < b.name:lower() end)
    return out
end
local function command(text)
    if coop8_net_command then return coop8_net_command(text) end     -- coop8_lobby.lua: one at a time (v0.4)
    local ok = pcall(fs.write, "coopnet_command.txt", text)
    log("command: " .. text .. " ok=" .. tostring(ok))
    return ok
end

-- Sessions (v0.4, coop8_lobby.lua): the "Session" line opens a page with the session's lines; pages from the lobby
-- script (Host a session, Search sessions...) stack on M.stack and are drawn like the menu's own lines.
local function split() return coop8_split_linked ~= nil and coop8_split_linked() == true end      -- (split screen: nothing to host, join or leave)
local function session_value()
    if split() then return "Split screen" end
    local s = coop8_session and coop8_session()
    if not s or s.state == "none" or s.state == "failed" then return "none" end
    if s.state == "hosting" then return ({ public = "Public", friends = "Friends only", invite = "Invite only" })[s.type] or "hosting" end
    if s.state == "joined" then return "with " .. (s.owner_name ~= "-" and s.owner_name or "the host") end
    return "..."
end
-- a page's on_show runs when it opens and when it is on top again (Search sessions sends its search then; final review
-- 2026-11-29: from F9 it never searched)
local function shown(page) if page and page.on_show then local ok, err = pcall(page.on_show) if not ok then log("page error: " .. tostring(err)) end end end
function coop8_menu_open_page(page) M.stack = M.stack or {} M.stack[#M.stack + 1] = page M.sel = 1 shown(page) return true end
function coop8_menu_back_page()
    if M.stack and #M.stack > 0 then table.remove(M.stack) M.sel = 1 shown(M.stack[#M.stack]) end
    return true
end
local function session_page()
    return { title = "Session", build = function()
        local lines = coop8_lobby_session_lines and coop8_lobby_session_lines("pause") or {}
        lines[#lines + 1] = { label = "Back", hint = "", run = function() coop8_menu_back_page() end }
        return lines
    end }
end

-- Your character (2026-11-30, from Molded Together's "You appear as"; cut to Ethan, Chris, Rose and Heisenberg the same
-- day): who the friend sees you as (COOP8_LOOKS, coop8_ghost.lua). One page: each character, and a line for a group
-- (Chris) that opens its page (his outfits). Picking one keeps it in the settings and coop8_ghost.lua sends it; in
-- third person we see ourselves as them too (coop8_ghost.lua update_self).
local function look_name() return coop8_look_by_key and coop8_look_by_key(S.look).name or "Ethan" end
function coop8_set_look(key)
    local c = coop8_look_by_key and coop8_look_by_key(key)
    if not c then return nil end
    S.look = c.key
    apply() save()
    say("Your friend sees you as " .. c.name)
    log("your character: " .. c.name)
    return c
end
-- the "Your character" page; open(page) / back() are the menu's (F9's or the pause menu's)
function coop8_look_pages(open, back)
    local function pick_line(c, label)
        return { label = label or c.name, value = (S.look == c.key) and "picked" or nil,
            hint = "You are " .. c.name .. ": your friend sees you as them, and so do you in third person.",
            run = function() coop8_set_look(c.key) end }
    end
    local function group_page(g)
        return { title = g, build = function()
            local lines = {}
            for _, c in ipairs(COOP8_LOOKS or {}) do if c.group == g then lines[#lines + 1] = pick_line(c, c.short) end end
            lines[#lines + 1] = { label = "Back", hint = "", run = function() back() end }
            return lines
        end }
    end
    return { title = "Your character", build = function()
        local lines, seen = {}, {}
        local mine = coop8_look_by_key and coop8_look_by_key(S.look)
        for _, c in ipairs(COOP8_LOOKS or {}) do
            if c.mode then                              -- (The Mercenaries' own: picked in its lobby)
            elseif not c.group then
                lines[#lines + 1] = pick_line(c)
            elseif not seen[c.group] then
                seen[c.group] = true
                local g = c.group
                lines[#lines + 1] = { label = g, value = (mine and mine.group == g) and (mine.short or "picked") or nil,
                    hint = g .. "'s outfits.", run = function() open(group_page(g)) end }
            end
        end
        lines[#lines + 1] = { label = "Back", hint = "", run = function() back() end }
        return lines
    end }
end
local function look_item(open, back)
    return { label = function() return "Your character", look_name() end,
        hint = "Who you are: Ethan, Chris (three outfits), Rose or Heisenberg. Your friend sees you as them, and so do you in third person.",
        run = function() open(coop8_look_pages(open, back)) end }
end

-- Give an item (2026-11-30). Village has no item box a player opens (its boxes are the story's: coop8_kit.lua), so this
-- page hands supplies over: the ones we carry that may be given (coop8_items_giveable: ammo, healing items, crafting
-- materials), as many as the page holds with "More..." for the next ones, then how many (one, half, all); the item
-- goes to the friend's bag (coop8_items_give), or comes back if their bag is full. open / back / refresh are the
-- menu's (F9's or the pause menu's), max its lines.
local function note_line(text, hint) return { label = text, hint = hint or "", note = true, run = function() end } end
-- (parties of up to 4, 2026-12-22) which friend: with more than one here a page with their names, then act(k); else act
-- of the one there is (nil: nobody)
local function which_friend(open, back, title, hint, act)
    local here = coop8_friends_here and coop8_friends_here(os.clock()) or {}
    if #here <= 1 then act(here[1] and here[1].k or nil) return end
    open({ title = title, build = function()
        local lines = {}
        for _, f in ipairs(coop8_friends_here(os.clock())) do
            lines[#lines + 1] = { label = coop8_friend_name and coop8_friend_name(f.k) or "Friend " .. f.k, hint = hint, run = function() back() act(f.k) end }
        end
        lines[#lines + 1] = { label = "Back", hint = "", run = function() back() end }
        return lines
    end })
end
coop8_menu_which_friend = which_friend       -- (for the tests)
function coop8_give_page(open, back, refresh, max, to)
    local P = { from = 1 }
    local function amount_page(id, name)
        return { title = name, build = function()
            local cur = nil
            for _, g in ipairs(coop8_items_giveable and coop8_items_giveable() or {}) do if g.id == id then cur = g end end
            local lines = {}
            if not cur then
                lines[#lines + 1] = note_line("None left to give")
            else
                local opts = { { "One", 1 } }
                if cur.n >= 4 then opts[#opts + 1] = { "Half", math.floor(cur.n / 2) } end
                if cur.n >= 2 then opts[#opts + 1] = { "All", cur.n } end
                for _, o in ipairs(opts) do
                    local label, n = o[1], o[2]
                    lines[#lines + 1] = { label = label, value = "x" .. n,
                        hint = "Your friend gets " .. cur.name .. " x" .. n .. " in their bag (it comes back if their bag is full).",
                        run = function() if coop8_items_give and coop8_items_give(cur.id, n, to) then back() end end }
                end
            end
            lines[#lines + 1] = { label = "Back", hint = "", run = function() back() end }
            return lines
        end }
    end
    return { title = "Give an item", build = function()
        local lines = {}
        local here = coop8_friend_pos and coop8_friend_pos(os.clock(), to) ~= nil
        local list = here and coop8_items_giveable and coop8_items_giveable() or {}
        if not here then lines[#lines + 1] = note_line("Your friend isn't connected", "Giving needs your friend in the game with you.")
        elseif #list == 0 then lines[#lines + 1] = note_line("Nothing you can give", "Ammo, healing items and crafting materials can be given.") end
        local n = #list
        local room = max - 1 - #lines                              -- (Back, the note)
        local paged = n > room
        if paged then room = room - 1 end                          -- (More...)
        local from = P.from
        if not paged or from > n then from = 1 end
        local last = math.min(n, from + room - 1)
        for i = from, last do
            local g = list[i]
            lines[#lines + 1] = { label = g.name, value = "x" .. g.n, hint = "Give your friend some of your " .. g.name .. ".",
                run = function() open(amount_page(g.id, g.name)) end }
        end
        if paged then
            lines[#lines + 1] = { label = "More...", value = from .. "-" .. last .. " of " .. n, hint = "The next items.",
                run = function() P.from = last < n and last + 1 or 1 if refresh then refresh() end end }
        end
        lines[#lines + 1] = { label = "Back", hint = "", run = function() back() end }
        return lines
    end }
end
local function give_item(open, back, refresh, max)
    return { label = function() return "Give an item" end, hint = "Ammo, healing items, crafting materials: to your friend's bag.",
        run = function()
            which_friend(open, back, "Give to whom?", "Ammo, healing items, crafting materials: to their bag.",
                function(k) open(coop8_give_page(open, back, refresh, max, k)) end)
        end }
end

-- Items ------------------------------------------------------------------------------------------------------------
local function go_item(open, back)
    return { label = function() return "Go to my friend" end, hint = "Puts you just behind your friend. Not during a cutscene.",
        run = function(now)
            which_friend(open, back, "Go to whom?", "Puts you just behind them. Not during a cutscene.", function(k)
                local was = k and coop8_use(k)
                local ok, err = pcall(go_to_friend, now or os.clock())
                if was then coop8_use(was) end
                if not ok then log("go to friend error: " .. tostring(err)) end
            end)
        end }
end
-- "Catch up to the host" (owner 2026-12-05: the friend always on the same page as the host): a guest takes the host's
-- story again as when it joined (coop8_join_catch_up: the host's chapter, every story step, then the host's side).
-- On this menu and the Session page (coop8_lobby.lua), for a guest in play only.
local CATCH = { label = function() return "Catch up to the host" end,
    hint = "Takes every story step the host has and your game is missing, then puts you at their side.",
    run = function(now) if coop8_join_catch_up then coop8_join_catch_up(now) end end }
coop8_menu_catch_line = CATCH
function coop8_menu_guest_now()
    return coop8_join_role ~= nil and coop8_join_role() == "guest" and (coop8_in_play == nil or coop8_in_play() == true)
end
local BODY = { label = function() return "Friend's body", S.show_body and "Shown" or "Hidden" end,
    hint = "Their character in your world. It's always hidden in cutscenes.",
    run = function() S.show_body = not S.show_body apply() save() end }
local COLLISION = { label = function() return "Player collision", S.collision and "On" or "Off" end,
    hint = "You can't walk through each other. It's off in scenes and tight spots, and lets go if you're stuck together.",
    run = function() S.collision = not S.collision apply() save() end }
coop8_menu_collision_item = COLLISION        -- (for the tests)
local ENEMIES_NEXT = { normal = "more", more = "much", much = "normal" }
local ENEMIES_TEXT = { normal = "Normal", more = "Tougher", much = "Much tougher" }
local ENEMIES = { label = function()
        local on, ours = "normal", true
        if coop8_tough_now then on, ours = coop8_tough_now() end
        if ours == false then return "Enemy strength", (ENEMIES_TEXT[on] or "Normal") .. " (host)" end
        return "Enemy strength", ENEMIES_TEXT[S.enemies] or "Normal"
    end,
    hint = "Tougher: enemies take more hits for each friend with you. Much tougher: more still, and they hit harder. The host picks.",
    run = function()
        if coop8_tough_now and select(2, coop8_tough_now()) == false then say("The host picks this") return end
        S.enemies = ENEMIES_NEXT[S.enemies] or "normal" apply() save()
    end }
coop8_menu_enemies_item = ENEMIES            -- (for the tests)
local SKIP_TEXT = { anyone = "Anyone", all = "Everyone agrees" }
local SKIP = { label = function()
        if coop8_tough_now and select(2, coop8_tough_now()) == false then
            return "Skip cutscenes", SKIP_TEXT[coop8_vote_rule_now and coop8_vote_rule_now() or "anyone"] .. " (host)"
        end
        return "Skip cutscenes", SKIP_TEXT[S.skip]
    end,
    hint = "Anyone: one player's skip skips for all. Everyone agrees: a skip is a vote, and it counts once all who are watching have voted. The host picks.",
    run = function()
        if coop8_tough_now and select(2, coop8_tough_now()) == false then say("The host picks this") return end
        S.skip = S.skip == "all" and "anyone" or "all" apply() save()
    end }
coop8_menu_skip_item = SKIP                  -- (for the tests)
local MARKER_NEXT = { far = "always", always = "off", off = "far" }
local MARKER_TEXT = { far = "When far", always = "Always", off = "Off" }
local MARKER = { label = function() return "Friend marker", MARKER_TEXT[S.marker] or "When far" end,
    hint = "Over your friend's head: how far they are and how they are. When they're 10 m off or more (and when they're down), always, or never.",
    run = function() S.marker = MARKER_NEXT[S.marker] or "far" apply() save() end }
-- (owner 2026-12-19: "a health bar for enemies so we can make sure the health pool is shared and both of our damages
-- are being reflected" - over the enemy, on/off here)
local ENEMY_BAR = { label = function() return "Enemy health", S.enemy_bars and "On" or "Off" end,
    hint = "A thin bar over an enemy once it's hurt, by you or your friend: you share its health, so both your hits show.",
    run = function() S.enemy_bars = not S.enemy_bars apply() save() end }
coop8_menu_enemy_bar_item = ENEMY_BAR        -- (for the tests)
local MSGS = { label = function() return "Co-op messages", S.messages and "On" or "Off" end,
    hint = "Words on screen about your friend. Being down is always shown.",
    run = function() S.messages = not S.messages apply() save() end }
local SUPPLIES = { label = function() return "Supplies", S.own_supplies and "Each your own" or "One shared world" end,
    hint = "Ammo, herbs, scrap: each of you finds your own, or picked up once for everyone. Key items always go to everyone.",
    run = function() S.own_supplies = not S.own_supplies apply() save() end }
local WORLD_NEXT = { fix = "report", report = "off", off = "fix" }
local WORLD_TEXT = { fix = "Fix", report = "Report only", off = "Off" }
local WORLD = { label = function() return "World check", WORLD_TEXT[S.world_check] or "Fix" end,
    hint = "Finds what differs between your two worlds (doors, crates, items) and fixes it. Report only writes it to the log.",
    run = function() S.world_check = WORLD_NEXT[S.world_check] or "fix" apply() save() end }
coop8_menu_world_check_item = WORLD          -- (for the tests)
local JOINING = { label = function() return "Joining", S.join_world == "own" and "My own save" or "The host's world" end,
    hint = "From the main menu into a host's game: a copy of their world with your items, or your own latest save.",
    run = function() S.join_world = S.join_world == "own" and "host" or "own" apply() save() end }
coop8_menu_joining_item = JOINING            -- (for the tests)
local LEAVE = { label = function() return "Leave co-op" end, hint = "Stops sharing (and leaves a session). Your game keeps going.",
    run = function()
        if coop8_join_force then coop8_join_force(nil) end
        if command("steamleave") then say("You left co-op") else say("Couldn't leave") end
    end }
local ITEMS = {
    go_item(function(p) coop8_menu_open_page(p) end, function() coop8_menu_back_page() end),
    -- (F9 builds its page every frame: after "More..." the cursor goes back onto "More...", review 2026-11-30)
    give_item(coop8_menu_open_page, coop8_menu_back_page, function() M.want_label = "More..." end, 9),
    ENEMIES, SKIP, BODY, COLLISION, MARKER, ENEMY_BAR, MSGS, SUPPLIES, WORLD, JOINING,
    look_item(coop8_menu_open_page, coop8_menu_back_page),
    { label = function() return "Session", session_value() end, hint = "Host or find a co-op session; invites.",
      run = function() coop8_menu_open_page(session_page()) end },
    { label = function() return "Join a friend" end, hint = "Steam friends playing with this mod. Join any time; you go to their chapter.",
      run = function()
          -- the session-aware page (an inviting friend's session, a hosting friend's in Search sessions)
          if coop8_lobby_pages and coop8_lobby_pages.join_friend then coop8_menu_open_page(coop8_lobby_pages.join_friend("pause", 7))
          else M.page, M.sel = "join", 1 end
      end },
    LEAVE,
    { label = function() return "Close" end, hint = "F9 (or both sticks in) opens this again.", run = function() M.open = false end },
}
local MAIN_ITEMS = ITEMS
local function split_items(items)
    local t = {}
    for _, it in ipairs(items) do if it ~= LEAVE and it.label() ~= "Join a friend" then t[#t + 1] = it end end
    return t
end
-- The pause menu's Co-op page (coop8_pausemenu.lua, 2026-11-30): the same lines in the game's own list, six at most
-- (its rows): Go to my friend, Give an item, Session, Settings (a page of their own), then Join a friend - or, while a
-- friend is linked (or a session holds us), Leave co-op in its row - and Back. Session and Join a friend open the
-- lobby's pages there.
local function pause_back() return { label = "Back", hint = "", run = function() if coop8_pausemenu_back then coop8_pausemenu_back() end end } end
local function pause_open(page) if coop8_pausemenu_open then coop8_pausemenu_open(page) end end
local function pause_pop() if coop8_pausemenu_back then coop8_pausemenu_back() end end
local function pause_refresh() if coop8_pausemenu_refresh then coop8_pausemenu_refresh() end end
-- linked: the friend's samples arriving, a session, or a Steam friend set in CoopNet (coopnet_status.txt
-- "peer=steam:<id>": a friend who is loading or away for a moment can still be left, review 2026-11-30)
local peer_t, peer_set = -100, false
local function linked_now()
    local now = os.clock()
    if coop8_friend_pos and (coop8_friend_pos(now) or (coop8_friends_here and #coop8_friends_here(now) > 0)) then return true end
    local s = coop8_session and coop8_session()
    if s ~= nil and (s.state == "hosting" or s.state == "joined") then return true end
    if now - peer_t > 2.0 or now < peer_t then
        peer_t = now
        peer_set = (("\n" .. (safe(fs.read, "coopnet_status.txt") or "")):find("\npeer=steam:%d") ~= nil)
    end
    return peer_set
end
local function pause_group(title, hint, ...)
    local lines = { ... }
    lines[#lines + 1] = pause_back()
    return { label = title, hint = hint, run = function() pause_open({ title = title, build = function() return lines end }) end }
end
function coop8_menu_pause_page()
    return { title = "Co-op", build = function()
        return {
            go_item(pause_open, pause_pop),
            give_item(pause_open, pause_pop, pause_refresh, 6),
            { label = function() return "Session", session_value() end, hint = split() and "The two of you, on this PC." or "Host or find a co-op session; invites.",
              run = function() pause_open({ title = "Session", build = function()
                  local lines = coop8_lobby_session_lines and coop8_lobby_session_lines("pmenu") or {}
                  lines[#lines + 1] = pause_back()
                  return lines
              end }) end },
            -- (two pages of their own, 2026-12-26: the list shows six rows, and all of them on one page lost the last ones, Back too)
            { label = "Settings", hint = "Game rules, what's on screen, your character.",
              run = function() pause_open({ title = "Settings", build = function()
                  return { pause_group("Game rules", "Enemy strength, skipping cutscenes, player collision, supplies.", ENEMIES, SKIP, COLLISION, SUPPLIES),
                      pause_group("On screen", "Friend's body, friend marker, enemy health, co-op messages.", BODY, MARKER, ENEMY_BAR, MSGS),
                      look_item(pause_open, pause_pop), pause_back() }
              end }) end },
            split() and pause_back() or linked_now() and LEAVE or { label = "Join a friend", hint = "Steam friends playing with this mod. Join any time; you go to their chapter.",
              run = function()
                  if coop8_lobby_pages and coop8_lobby_pages.join_friend then pause_open(coop8_lobby_pages.join_friend("pmenu", 6)) end
              end },
            not split() and pause_back() or nil,
        }
    end }
end
-- The "Join a friend" page, read fresh each time it is drawn.
local function join_items()
    local list = { }
    for _, f in ipairs(friends_list()) do
        list[#list + 1] = {
            label = function() return f.name, f.invites and "invites you" or "playing" end,
            hint = "Joins " .. f.name .. ". You go to their chapter and to their side.",
            run = function()
                if command("steam " .. f.id) then say("Joining " .. f.name .. "...") M.page, M.sel = nil, 1 end
            end }
        if #list >= 6 then break end
    end
    if #list == 0 then
        list[1] = { label = function() return "No friends with the mod online" end,
            hint = "Your friend needs the mod installed and the game running.", run = function() end }
    end
    list[#list + 1] = { label = function() return "Back" end, hint = "", run = function() M.page, M.sel = nil, 1 end }
    return list
end
-- a lobby page's lines as menu lines (its build gives them afresh each time they are drawn)
local function page_items(page)
    local lines = page.build and page.build() or page.lines or {}
    local out = {}
    for _, line in ipairs(lines) do
        out[#out + 1] = {
            label = function()
                local lab = type(line.label) == "function" and line.label() or line.label
                local val = line.value
                if type(val) == "function" then val = val() end
                return tostring(lab or ""), val
            end,
            hint = (type(line.hint) == "function" and line.hint() or line.hint) or "",
            run = line.run or function() end }
    end
    return out
end
local function current_items()
    if M.stack and #M.stack > 0 then return page_items(M.stack[#M.stack]) end
    if M.page == "join" then return join_items() end
    local guest, ask = coop8_menu_guest_now(), coop8_hostworld_can_ask and coop8_hostworld_can_ask()
    if guest or ask then             -- a guest: Catch up to the host after Go to my friend; a joiner too: the host's world
        local t = { MAIN_ITEMS[1], guest and CATCH or nil }
        if ask then t[#t + 1] = coop8_hostworld_line(coop8_menu_open_page, coop8_menu_back_page) end
        for i = 2, #MAIN_ITEMS do t[#t + 1] = MAIN_ITEMS[i] end
        return split() and split_items(t) or t
    end
    return split() and split_items(MAIN_ITEMS) or MAIN_ITEMS
end
-- (bot tests) the lines as they are now: { label, value, run }
function coop8_menu_items_now()
    local out = {}
    for _, it in ipairs(current_items()) do local lab, val = it.label() out[#out + 1] = { label = lab, value = val, run = it.run } end
    return out
end

-- Input ------------------------------------------------------------------------------------------------------------
-- (split screen: the keys are the keyboard player's, the controller is this player's own: coop8_split.lua)
local function down(vk) return (coop8_split_keys == nil or coop8_split_keys()) and safe(reframework.is_key_down, reframework, vk) == true end
local function pressed(vk)
    local d = down(vk)
    local was = M.keys[vk]
    M.keys[vk] = d
    return d and not was
end

-- Controller: via.hid.GamePad's merged device (every pad, the Steam Deck's own controls included) gives the held
-- buttons as via.hid.GamePadButton flags (values read from the game 2026-11-28). M.pad_test, when set (dev only),
-- stands in for the real buttons.
local PAD = { up = 1, down = 2, a = 131072, b = 262144, a_raw = 32, b_raw = 128, l3 = 4096, r3 = 8192 }
local pad_td = sdk.find_type_definition("via.hid.GamePad")
local function pad_buttons()
    if M.pad_test then return M.pad_test end
    local own = coop8_split_buttons and coop8_split_buttons()
    if own then return own end
    local gp = safe(sdk.get_native_singleton, "via.hid.GamePad")
    if not gp or not pad_td then return 0 end
    local dev = safe(sdk.call_native_func, gp, pad_td, "getMergedDevice", 0)
    local b = dev and safe(dev.call, dev, "get_Button")
    return tonumber(b) or 0
end
M.pad_prev = M.pad_prev or 0
local function pad_edges()
    local b = pad_buttons()
    local prev = M.pad_prev
    M.pad_prev = b
    local function held(m) return b & m == m end
    local function new(m) return held(m) and (prev & m) ~= m end
    return {
        toggle = new(PAD.l3 | PAD.r3),
        up = new(PAD.up), down = new(PAD.down),
        ok = new(PAD.a) or new(PAD.a_raw), back = new(PAD.b) or new(PAD.b_raw),
    }
end

-- Drawing ----------------------------------------------------------------------------------------------------------
local fonts = nil
local function load_fonts(h)
    if fonts ~= nil then return fonts end
    fonts = false
    if not (imgui and imgui.load_font and imgui.push_font) then return fonts end
    local k = math.max(0.8, math.min(2.2, h / 1080))
    local ok1, big = pcall(imgui.load_font, nil, math.floor(30 * k))
    local ok2, body = pcall(imgui.load_font, nil, math.floor(19 * k))
    local ok3, small = pcall(imgui.load_font, nil, math.floor(15 * k))
    if ok1 and ok2 and ok3 and big and body and small then fonts = { big = big, body = body, small = small, k = k, t = os.clock() } end
    return fonts
end
local function text(s, x, y, col, size)
    local f = fonts and os.clock() - fonts.t > 1.0 and fonts[size or "body"] or nil
    if f then pcall(imgui.push_font, f) end
    pcall(draw.text, s, x, y, col)
    if f then pcall(imgui.pop_font) end
end
local function text_w(s, size)
    local f = fonts and os.clock() - fonts.t > 1.0 and fonts[size or "body"] or nil
    if f and imgui.calc_text_size then
        pcall(imgui.push_font, f)
        local v = safe(imgui.calc_text_size, s)
        pcall(imgui.pop_font)
        if v and v.x then return v.x end
    end
    return #s * 8
end
local function spaced(s) return (s:gsub(".", "%0 "):sub(1, -2)) end
local function rect(x, y, w, h, col) pcall(draw.filled_rect, x, y, w, h, col) end
local function frame(x, y, w, h, col) pcall(draw.outline_rect, x, y, w, h, col) end
local function line(x1, y1, x2, y2, col) pcall(draw.line, x1, y1, x2, y2, col) end
-- a small diamond, the menu's one ornament
local function diamond(cx, cy, r, col)
    line(cx - r, cy, cx, cy - r, col) line(cx, cy - r, cx + r, cy, col)
    line(cx + r, cy, cx, cy + r, col) line(cx, cy + r, cx - r, cy, col)
end
local function rule(x, y, w, col)
    line(x, y, x + w * 0.5 - 12, y, col)
    line(x + w * 0.5 + 12, y, x + w, y, col)
    diamond(x + w * 0.5, y, 5, col)
end

local function draw_menu(now)
    local ITEMS = current_items()
    if M.sel > #ITEMS then M.sel = #ITEMS end
    local size = safe(imgui.get_display_size)
    local W, H = size and size.x or 1920, size and size.y or 1080
    load_fonts(H)
    local k = fonts and fonts.k or (H / 1080)
    rect(0, 0, W, H, C.veil)

    local pw, ph = math.floor(620 * k), math.floor((320 + #ITEMS * 40) * k)
    local x, y = math.floor((W - pw) / 2), math.floor((H - ph) / 2)
    rect(x, y, pw, ph, C.panel)
    rect(x + 6 * k, y + 6 * k, pw - 12 * k, ph - 12 * k, C.panel2)
    frame(x, y, pw, ph, C.bronze_dim)
    frame(x + 6 * k, y + 6 * k, pw - 12 * k, ph - 12 * k, C.bronze_dim)
    for _, c in ipairs({ { x, y }, { x + pw, y }, { x, y + ph }, { x + pw, y + ph } }) do diamond(c[1], c[2], 7 * k, C.bronze) end

    local pad = math.floor(46 * k)
    local cx, cy, cw = x + pad, y + math.floor(34 * k), pw - 2 * pad
    local top = M.stack and M.stack[#M.stack]
    local title = spaced(top and tostring(top.title or "Co-op"):upper() or (M.page == "join" and "JOIN A FRIEND" or "CO-OP"))
    text(title, x + (pw - text_w(title, "big")) / 2, cy, C.bone, "big")
    cy = cy + math.floor(46 * k)
    local sub = "Village co-op  " .. VERSION
    text(sub, x + (pw - text_w(sub, "small")) / 2, cy, C.ash, "small")
    cy = cy + math.floor(30 * k)
    rule(cx, cy, cw, C.bronze)
    cy = cy + math.floor(22 * k)

    -- the friend
    local s = friend(now)
    local fstate, fcol
    if not s then fstate, fcol = "not connected", C.ash
    elseif coop8_revive and coop8_revive.friend_down then fstate, fcol = "DOWN - go to them", C.red
    else
        local p = my_pos()
        local d = p and math.sqrt((s.px - p.x) ^ 2 + (s.py - p.y) ^ 2 + (s.pz - p.z) ^ 2)
        fstate, fcol = d and string.format("with you, %.0f m away", d) or "connected", C.frost
    end
    text("Your friend", cx, cy, C.ash, "body")
    text(fstate, cx + cw - text_w(fstate, "body"), cy, fcol, "body")
    cy = cy + math.floor(30 * k)
    -- who leads the objectives (coop8_join.lua; a joiner still behind / ahead follows its own)
    local role = coop8_join_role and coop8_join_role()
    local following = coop8_join_following and coop8_join_following()
    if following == nil then following = role == "guest" or role == "joiner" end
    local lead = (role == "host" and "you") or (following and "your friend") or (s and "both" or "-")
    text("Objectives led by", cx, cy, C.ash, "body")
    text(lead, cx + cw - text_w(lead, "body"), cy, C.bone, "body")
    cy = cy + math.floor(30 * k)
    local you = (coop8_revive and coop8_revive.downed) and "down" or "up"
    text("You", cx, cy, C.ash, "body")
    text(you, cx + cw - text_w(you, "body"), cy, you == "down" and C.red or C.bone, "body")
    cy = cy + math.floor(30 * k)
    local where = chapter_name() .. "   step " .. story_step()
    text("Story", cx, cy, C.ash, "body")
    text(where, cx + cw - text_w(where, "body"), cy, C.bone, "body")
    cy = cy + math.floor(34 * k)
    rule(cx, cy, cw, C.bronze_dim)
    cy = cy + math.floor(24 * k)

    -- items
    local rowh = math.floor(40 * k)
    for i, it in ipairs(ITEMS) do
        local label, value = it.label()
        local sel = i == M.sel
        if sel then
            rect(cx - 14 * k, cy - 6 * k, cw + 28 * k, rowh - 4 * k, C.blood_hi)
            line(cx - 14 * k, cy - 6 * k, cx - 14 * k, cy + rowh - 10 * k, C.bronze)
            diamond(cx - 2 * k, cy + 11 * k, 4 * k, C.bronze)
        end
        text(label, cx + 14 * k, cy, sel and C.bone or C.ash, "body")
        if value then text(value, cx + cw - text_w(value, "body"), cy, sel and C.bone or C.bronze, "body") end
        cy = cy + rowh
    end
    cy = cy + math.floor(6 * k)
    local hint = ITEMS[M.sel] and ITEMS[M.sel].hint or ""
    if M.msg and now - M.msg_t < 3 then text(M.msg, cx, cy, C.ember, "small")
    else text(hint, cx, cy, C.ash, "small") end

    local keys = (M.pad_prev ~= 0 or M.pad_seen) and "D-pad   choose        A   select        B   close"
        or "Up / Down   choose        Enter   select        Backspace   close"
    if M.pad_prev ~= 0 then M.pad_seen = true end
    text(keys, x + (pw - text_w(keys, "small")) / 2, y + ph - math.floor(40 * k), C.bronze_dim, "small")
end

re.on_frame(function()
    if coop8_menu_gen ~= GEN then return end
    local now = os.clock()
    local ok, err = pcall(function()
        local p = pad_edges()
        local toggle = pressed(OPEN_KEY) or p.toggle
        local screen = (toggle or M.open) and game_screen(now) or nil
        if screen and M.open then                -- one of the game's screens showed: this menu shuts (see game_screen)
            M.open = false
            log("closed: one of the game's screens showed (" .. screen .. ")")
        end
        if toggle then
            if screen == "pause" and coop8_pausemenu_open and coop8_pausemenu_state and coop8_pausemenu_state() == "game" then
                coop8_pausemenu_open(coop8_menu_pause_page())
            elseif screen == "main" and coop8_gamemenu_open and coop8_lobby_root_page and coop8_gamemenu_state
                and coop8_gamemenu_state("main") == "game" then
                coop8_gamemenu_open("main", coop8_lobby_root_page())
            elseif not screen then
                M.open = not M.open M.sel = 1 M.page = nil M.stack = nil
            end
        end
        if not M.open then return end
        if pressed(0x08) or p.back then
            if M.stack and #M.stack > 0 then coop8_menu_back_page()
            elseif M.page then M.page, M.sel = nil, 1 else M.open = false end
            return
        end
        local ITEMS = current_items()
        if M.want_label then
            for i, it in ipairs(ITEMS) do if it.label() == M.want_label then M.sel = i end end
            M.want_label = nil
        end
        if pressed(0x26) or p.up then M.sel = (M.sel - 2) % #ITEMS + 1 end
        if pressed(0x28) or p.down then M.sel = M.sel % #ITEMS + 1 end
        if pressed(0x0D) or pressed(0x27) or p.ok then local it = ITEMS[M.sel] or ITEMS[1] it.run(now) end
        if M.open then draw_menu(now) end
    end)
    if not ok then log("frame error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. "): F9 or L3 + R3 opens the co-op menu")
