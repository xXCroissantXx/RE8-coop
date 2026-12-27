-- coop8_split.lua: village-coop, split screen: two games on one PC, each with half the screen (docs/superpowers/specs/2026-12-26-split-screen-design.md).
-- Two roles (docs/superpowers/specs/2026-12-26-split-in-lobby-design.md):
-- * Player 2's private copy of the game, made by split-screen.ps1: data/coop8_split_copy.txt ("player=2") says this folder is one. The helper's
--   choices are in data/coop8_split.txt, written before the start and every 5 s; what this game says back is in data/coop8_split_status.txt.
--   Saves: it uses its own folder (Steam's remote/win64_save_split2), set as this script loads, and nothing is ever written unless the game says
--   at that moment that it is that folder - whatever the helper does, also when somebody opens the copy by hand.
-- * Player 1's own game: ordinary, with the normal saves, until coop8_split_begin (the Co-op lobby) and again after coop8_split_end. Until the first
--   begin nothing is hooked. coop8_split_add / _again / _remove (the lobby's lines) go through coop8_split_step: the plugin's own session for the
--   two games, half the screen, and the helper (split-screen.ps1, data/coop8_split_want.txt and coop8_split_helper.txt). What the game had (window, picture, frame rate, graphics) is written to data/coop8_split_before.txt first and put
--   back at the end, or at the next start if the game died in between.
-- The way in the game (display type, one controller for a game, own save folder) is as in kingkiller1195's re7mp (MIT), found again for Village.
-- Pure: coop8_split_marker(text) -> 2 or nil; _read(text, now) -> settings or nil; _keep(have, new, player) -> settings; _may_write(player, path) -> bool
local GEN = (coop8_split_gen or 0) + 1
coop8_split_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_split] " .. tostring(msg)) end end

local FRESH_FOR, FPS_MIN, FPS_MAX = 30, 30, 120
function coop8_split_marker(text)
    if type(text) ~= "string" then return nil end
    return tonumber(text:match("^player=(2)%s*$"))
end
local function folder(player) return "./win64_save_split" .. player end
function coop8_split_may_write(player, path)
    return player == 2 and path == folder(player)
end
-- (two players, one keyboard at most)
local function choices(player, inputs, fps, light, sound)
    local keyboards = 0
    for _, w in ipairs(inputs) do
        if w ~= "keyboard" and w ~= "pad" then return nil end
        if w == "keyboard" then keyboards = keyboards + 1 end
    end
    if keyboards > 1 or #inputs ~= 2 then return nil end
    fps = math.floor(tonumber(fps) or 60)
    if fps <= 0 then fps = 60 end
    return { player = player, players = 2, inputs = { inputs[1], inputs[2] }, fps = math.max(FPS_MIN, math.min(FPS_MAX, fps)), light = light == true,
        sound = sound == "both" and "both" or "p1" }
end
-- (every line there, the last one "end=1": a file read while it is written doesn't count)
function coop8_split_read(text, now)
    if type(text) ~= "string" then return nil end
    local t = {}
    for k, v in text:gmatch("(%w+)=([^\r\n]*)") do t[k] = v end
    local at, player = tonumber(t.time), tonumber(t.player)
    if t.v ~= "1" or t["end"] ~= "1" or not at or math.abs(now - at) > FRESH_FOR or not (player == 1 or player == 2) then return nil end
    local inputs = {}
    for w in (t.inputs or ""):gmatch("[^,]+") do inputs[#inputs + 1] = w end
    return choices(player, inputs, t.fps, t.light == "1", t.sound)
end
-- (the launcher closed while playing: the settings taken stay as they are)
function coop8_split_keep(have, new, player)
    if new and new.player == player then return new end
    return have
end
-- The camera of a narrow half (side by side): at the game's usual angle (51.3 up and down) it shows 65 degrees across instead of 46. Every
-- other angle is widened alike, so aiming still zooms in. A half as wide as a whole screen keeps the game's own.
local USUAL, ACROSS, WIDEST = 51.32, 65, 85
function coop8_split_view_fov(aspect, fov)
    local k = math.tan(math.rad(ACROSS / 2)) / (aspect * math.tan(math.rad(USUAL / 2)))
    if k <= 1 or fov >= WIDEST then return fov end
    return math.min(WIDEST, 2 * math.deg(math.atan(k * math.tan(math.rad(fov / 2)))))
end
-- Whose controller is whose: st = { has = { [player] = device number }, down = { [device] = buttons last time } }, seen = { [device] = buttons }.
-- A new press on a controller nobody has goes to the first player who wants one; one that is gone from the list is taken from its player.
local REAL = 0x1FFFF                            -- (the buttons themselves: not the sticks' stand-ins, nor "decide" and "cancel")
function coop8_split_claim(st, seen, inputs)
    st = st or { has = {}, down = {} }
    local out, taken, order = { has = {}, down = {} }, {}, {}
    for p = 1, #inputs do
        local d = st.has[p]
        if d and seen[d] and inputs[p] == "pad" then out.has[p] = d taken[d] = true end
    end
    for d, b in pairs(seen) do
        out.down[d] = b & REAL
        if not taken[d] and st.down[d] and (out.down[d] & ~st.down[d]) ~= 0 then order[#order + 1] = d end
    end
    table.sort(order)
    for _, d in ipairs(order) do
        for p = 1, #inputs do
            if inputs[p] == "pad" and not out.has[p] then out.has[p] = d break end
        end
    end
    return out
end
function coop8_split_pad_word(has) return "splitpad " .. (has[1] or "-") .. " " .. (has[2] or "-") end
function coop8_split_pad_take(text)
    local a, b = tostring(text):match("^splitpad ([%d%-]+) ([%d%-]+)$")
    local x, y = tonumber(a), tonumber(b)
    if not a or (a ~= "-" and not x) or (b ~= "-" and not y) or (x and x == y) then return nil end
    return { x, y }
end
-- (player 1's game decides, or the one that is there alone)
function coop8_split_pad_leads(player, other_here) return player == 1 or not other_here end
-- what we have, and for whom we have nothing what the other game says, if that controller is there and nobody else's
function coop8_split_pad_adopt(has, other, seen)
    local out = {}
    for p = 1, 2 do if has[p] and seen[has[p]] ~= nil then out[p] = has[p] end end
    for p = 1, 2 do
        local d = other and other[p]
        if d and not out[p] and seen[d] ~= nil and out[3 - p] ~= d then out[p] = d end
    end
    return out
end
-- One look at the controllers in one game -> its new st. o = { player, inputs, seen, other_here, other_has (what the other game says; nil: not heard),
-- now, start (when this game's script began) }. Player 1's game hands them out, also to a player 2 when player 1 has the keyboard. Just started, it
-- first waits a moment for what a player 2 already playing holds: their next press must not become player 1's.
local ALONE_AFTER, HEAR_FIRST = 15.0, 4.0
function coop8_split_turn(st, o)
    st = st or { has = {}, down = {} }
    local alone = not o.other_here and (st.alone or o.now) or nil
    local out
    if coop8_split_pad_leads(o.player, o.other_here) then
        local has, inputs = coop8_split_pad_adopt(st.has, o.other_has, o.seen), nil
        if o.player == 1 then
            if (o.other_here and o.other_has) or o.now - o.start >= HEAR_FIRST then inputs = o.inputs end
        elseif o.now - (alone or o.now) > ALONE_AFTER then      -- (player 2's game alone gives out player 2's only, and not before the other had time to start)
            inputs = { "keyboard", o.inputs[2] }
        end
        out = coop8_split_claim({ has = has, down = st.down }, o.seen, inputs or {})
        if not inputs then out.has = has elseif o.player ~= 1 then out.has = coop8_split_pad_adopt(out.has, has, o.seen) end
    else
        out = { has = coop8_split_pad_adopt(o.other_has or {}, st.has, o.seen), down = o.seen }
    end
    out.alone = alone
    return out
end
-- The words in the middle of a half: lines, or none. cfg: the launcher's settings (nil for secs seconds now), pad: "ask" while a controller is missing
-- (two: player 2's own half isn't on the screen and their controller is missing: player 1's picture asks for it)
-- (for player 2's game, two: it has the whole screen, and player 1 may want theirs back)
function coop8_split_says(player, save, cfg, pad, first_has, secs, two)
    if save == "bad" then return { "This game can't reach player 2's saves. Nothing will be saved.", "Close it and add player 2 again in player 1's Co-op lobby." } end
    if not cfg then
        if secs < 5 then return {} end
        return { "This is player " .. tostring(player) .. "'s split-screen game.", "Close it and add player 2 in player 1's Co-op lobby." }
    end
    local back = player == 2 and two and "Player 1: " .. (cfg.inputs[1] == "pad" and "B" or "Esc") .. " brings your own screen back" or nil
    if pad ~= "ask" then return player == 1 and two and { "Player 2: press any button on your controller" } or { back } end
    if player == 2 and cfg.inputs[1] == "pad" and not first_has then return { "Player 1 first.", back } end
    return { "Player " .. player .. ": press any button on your controller", back }
end

-- What the screen shows (owner 2026-12-26: "I don't think cutscenes or the main menu ... should be split screen just when actual gameplay is
-- happening"): split while both play or one of them does; else one game, whole. Each game says where it stands: "play", "scene" (a cutscene), "menu"
-- (the main menu, the co-op lobby), "load", "ask" (a screen there that waits for its player), "wait" (player 2 left at the menu while player 1
-- plays); nil: not there. own: player 2 picks their character; kept: player 1 took the screen back from player 2's question, or player 2 has no
-- controller to answer it with. Nobody may wait unseen for a press only they can give. -> 0 split, 1 or 2: that player's game
function coop8_split_screen(one, two, own, kept)
    if two == "play" or one == "play" and two == "scene" then return 0 end
    if (one == "play" or one == "scene") and (two == "ask" or two == "wait") then return 0 end
    if two == "scene" and (one == "menu" or one == "ask") then return 0 end
    if own and one == "menu" and (two == "menu" or two == "ask") then return 2 end
    return two == "ask" and not kept and (one == "menu" or one == "load") and 2 or 1
end
-- Player 2's game at the menu while player 1 plays: left there? Not while it is only on its way in (since: nothing under way since then; nil:
-- player 1 doesn't play). played: they were in play and went to the menu themselves
local LEFT_AFTER = 8.0
function coop8_split_left(played, since, now) return since ~= nil and (played or now - since >= LEFT_AFTER) end
-- (changed once it has been the same for a moment: between two scenes, or a scene and a load, there are steps of a few frames)
local TO_SPLIT, TO_WHOLE = 1.0, 0.2
function coop8_split_settle(st, v, now)
    if not st then return { v = v } end
    if v == st.v then return { v = v } end
    if st.new ~= v then return { v = st.v, new = v, since = now } end
    if now - st.since >= (v == 0 and TO_SPLIT or TO_WHOLE) - 0.001 then return { v = v } end
    return st
end
-- A game that isn't on the screen doesn't listen to its player: nothing is picked unseen
function coop8_split_deaf(player, show) return show ~= nil and show ~= 0 and show ~= player end
-- Back from The Mercenaries both games are in the Bonuses list: player 2's closes by itself while it isn't seen (over: the screen over their menu)
function coop8_split_closes(show, over) return show == 1 and over == "GUIBonusMenuGE" end
-- Where a game stands. o: what is seen in it (play, scene, menu, over: a screen over the menu, ask: a question of the mod's own there, busy: its start is
-- under way, alone: coop8_split_left, title, loading, film: one plays over the whole picture), last and last_t: what it was, seen: past its
-- opening (a menu or play was there), now, born: when the scripts began. What can't be told is play, that is: on the screen (the game over screen, a film).
local BETWEEN, OPENING = 3.0, 180.0
function coop8_split_at(o)
    if o.loading then return "load" end
    if o.menu then return (o.over or o.ask) and "ask" or o.busy and "load" or o.alone and "wait" or "menu" end
    if o.scene or o.film and (o.play or o.seen) and not o.title then return "scene" end
    if o.play then return "play" end
    if o.title then return "load" end
    if not o.seen then return o.now - o.born < OPENING and "load" or "ask" end
    return o.last ~= nil and o.last ~= "play" and o.now - o.last_t <= BETWEEN and o.last or "play"
end
-- What the games say to each other ("scr" in their member data): where this one stands, and player 1's also what the screen shows (3: a monitor each)
function coop8_split_scr_word(state, show) return state .. (show and " " .. show or "") end
function coop8_split_scr_take(text)
    local a, b = tostring(text or ""):match("^(%a+) ?([0123]?)$")
    if not a then return nil end
    return a, tonumber(b)
end
-- Player 2 picks their character on the whole screen: from player 1's line until their Ready. act: "ask", "back" (player 1 takes the screen back) or nil;
-- ready: player 2's. The Ready they had before doesn't count: their game takes it off as soon as it is on the screen.
local HEARD_IN = 5.0
function coop8_split_own(o, act, ready, now)
    if act == "ask" then return { since = now } end
    if not o or act == "back" then return nil end
    if not ready then return { since = o.since, picking = true } end
    return not o.picking and now - o.since < HEARD_IN and o or nil
end

-- What player 1's game had before: { window = 0 window, 1 full screen, 2 borderless; display (the full screen size), view (the picture's shape),
-- fps, hdr, texture, shadow, upscale, place = "x,y,w,h,style" or "-" }
local HAD = { "window", "display", "view", "fps", "hdr", "texture", "shadow", "upscale" }
function coop8_split_before_text(t)
    local out = { "v=1" }
    for _, k in ipairs(HAD) do out[#out + 1] = k .. "=" .. tostring(t[k]) end
    out[#out + 1] = "place=" .. (t.place or "-") out[#out + 1] = "end=1"
    return table.concat(out, "\n") .. "\n"
end
function coop8_split_before_read(text)
    if type(text) ~= "string" then return nil end
    local t, out = {}, {}
    for k, v in text:gmatch("(%w+)=([^\r\n]*)") do t[k] = v end
    if t.v ~= "1" or t["end"] ~= "1" then return nil end
    for _, k in ipairs(HAD) do
        out[k] = tonumber(t[k])
        if not out[k] then return nil end
        out[k] = math.tointeger(out[k]) or out[k]
    end
    out.place = t.place and t.place:match("^%-?%d+,%-?%d+,%d+,%d+,%d+$") or "-"
    return out
end
-- (what is known about "in front" is a moment old, and full screen on a game that isn't there any more hangs it: twice in a row then)
function coop8_split_front(n, front) return front and math.min((n or 0) + 1, 2) or 0 end
-- What still has to be written to be back, in this order. Full screen is only taken by a game that is in front: forced on one behind other
-- windows, it resized itself for ever (2026-12-26). HDR and a window's place come once the kind of window is right again.
function coop8_split_back_step(now, before, front)
    local out = {}
    for _, k in ipairs({ "display", "view", "fps", "texture", "shadow", "upscale" }) do
        if math.abs(now[k] - before[k]) > (k == "fps" and 0.5 or 0) then out[#out + 1] = { k, before[k] } end
    end
    if now.window ~= before.window then
        if before.window ~= 1 or front then out[#out + 1] = { "window", before.window } end
    else
        if now.hdr ~= before.hdr then out[#out + 1] = { "hdr", before.hdr } end
        if before.window == 0 and before.place ~= "-" and now.place ~= before.place then out[#out + 1] = { "place", before.place } end
    end
    return out
end

-- Adding and removing player 2, from player 1's lobby: one step. want = { on, press (counts up with every pick), linked (the plugin says the two
-- games' own session is open), look (the page is open) }, h = the helper's last words or nil, now in s. st.phase: off, starting, on, lost (player 2's
-- game closed by itself, or didn't come back: their seat stays until they are removed), failed (they were never there). st.half: this game takes half the screen, .link: the session is the two games' own, .ask/.id: what the helper is
-- asked, .start: start it now, .msg: a sentence for the lobby.
local SILENT, STARTS, LATER, LINK_IN = 10, 3, 60, 5
function coop8_split_step(st, want, h, now)
    local o = {}
    for k, v in pairs(st or { phase = "off", id = 0, press = 0, tries = 0, heard = now, since = now, done = true }) do o[k] = v end
    o.start = nil
    local function ask(what) o.ask, o.id, o.done = what, math.max(o.id + 1, now), false end
    local function start() o.start, o.heard = true, now end
    local function fail(msg) o.phase, o.msg = o.had and "lost" or "failed", msg ask("one") end
    if want.press ~= o.press then
        o.press, o.tries, o.since, o.msg = want.press, 0, now, nil
        if want.on then o.phase = "starting" ask("two") start()
        elseif o.phase ~= "off" then o.phase, o.had = "off", nil ask("one") o.heard = now end
    elseif want.look and o.done and (o.phase == "off" or o.phase == "failed") and not (h and now - h.time < 4) and (o.ask ~= "look" or now - o.heard >= SILENT) then
        ask("look") o.done = true start()
    end
    if h and h.time > o.heard then o.heard, o.tries = h.time, 0 end
    if h and h.id == o.id and not o.start then
        if o.ask == "one" and h.phase == "idle" then o.done = true
        elseif o.phase == "starting" or o.phase == "on" then
            if h.phase == "running" then o.phase, o.msg, o.had = "on", nil, true
            elseif h.phase == "closed" then o.phase, o.msg = "lost", h.msg
            elseif h.phase == "failed" then fail(h.msg)
            elseif o.phase == "starting" and h.msg ~= "" then o.msg = h.msg end
        end
    end
    if o.phase == "starting" and not want.linked and now - o.since > LINK_IN then fail("The two games couldn't be linked. Is something else using the connection?") end
    local busy = o.phase == "starting" or o.phase == "on" or (o.ask == "one" and not o.done)
    if busy and now - o.heard >= (o.tries < STARTS and SILENT or o.phase == "on" and LATER or SILENT) then
        if o.tries < STARTS or o.phase == "on" then o.tries = o.tries + 1 start()
        elseif o.phase == "starting" then fail("Split screen's helper doesn't start. Running Install.cmd again may help.") o.done = true
        else o.done = true end
    end
    o.half = o.phase == "starting" or o.phase == "on"
    o.link = o.half or o.phase == "lost"
    return o
end
-- The notes between this game and the helper (split-screen.ps1)
function coop8_split_want_text(st, cfg, half, show)
    return ("v=1\nwant=%s\nhalf=%d\nshow=%d\ninputs=%s,%s\nlayout=%s\nfps=%d\nlight=%d\nid=%d\nend=1\n"):format(st.ask, half and 1 or 0, show or 0, cfg.inputs[1], cfg.inputs[2], cfg.screen or "stacked",
        math.floor(cfg.fps), cfg.light and 1 or 0, st.id)
end
local function whole_note(text)
    local t = {}
    for k, v in ("\n" .. (text or "")):gmatch("[\r\n](%w+)=([^\r\n]*)") do t[k] = v end
    return t.v == "1" and t["end"] == "1" and math.tointeger(tonumber(t.id)) and t or nil
end
function coop8_split_want_read(text)
    local t = whole_note(text)
    local a, b = (t and t.inputs or ""):match("^(%a+),(%a+)$")
    if not a then return nil end
    return { ask = t.want, id = math.tointeger(tonumber(t.id)), show = tonumber(t.show) or 0, cfg = { inputs = { a, b }, screen = t.layout, fps = tonumber(t.fps) or 60, light = t.light == "1" } }
end
function coop8_split_helper_read(text)
    local t = whole_note(text)
    return t and { id = math.tointeger(tonumber(t.id)), phase = t.phase or "", msg = t.msg or "", monitors = tonumber(t.monitors) or 1, room = tonumber(t.room) or 99, time = tonumber(t.time) or 0 }
end
-- The page's choices, one picked: one keyboard at most, "one monitor each" only where there are two
local FPS, SCREENS = { 30, 60, 90, 120 }, { "stacked", "side", "monitors" }
local function after(list, v) for i, x in ipairs(list) do if x == v then return list[i % #list + 1] end end return list[1] end
function coop8_split_choose(c, k, monitors)
    local o = {}
    for a, b in pairs(c) do o[a] = b end
    if k == "one" or k == "two" then
        o[k] = c[k] == "pad" and "keyboard" or "pad"
        if o[k] == "keyboard" then o[k == "one" and "two" or "one"] = "pad" end
    elseif k == "screen" then
        o.screen = after(SCREENS, c.screen)
        if o.screen == "monitors" and monitors < 2 then o.screen = "stacked" end
    elseif k == "fps" then o.fps = after(FPS, math.floor(c.fps))
    elseif k == "light" then o.light = not c.light end
    return o
end

-- This folder: a copy or not -----------------------------------------------------------------------------------------
local marker = safe(fs.read, "coop8_split_copy.txt")
if type(marker) ~= "string" then marker = "" end
local PLAYER = coop8_split_marker(marker)
local COPY = marker ~= ""                       -- (a marker nobody can read: still a copy, and it saves nowhere)
local old = coop8_split
coop8_split = { save = "wait", on = old and old.on or false, before = old and old.before or nil, back = old and old.back or nil, cfg = old and old.cfg or nil, pads = old and old.pads or nil, pad_at = old and old.pad_at or nil, born = old and old.born or os.clock() }
local S = coop8_split
function coop8_split_on() return COPY or S.on end
function coop8_split_player()
    if COPY then return PLAYER end
    return S.on and 1 or nil
end
function coop8_split_cfg() return S.cfg end

-- The save folder ----------------------------------------------------------------------------------------------------
local SERVICE = "via.storage.saveService.SaveService"
local function service(name, ...)
    local a = table.pack(...)
    return safe(function()
        local td = sdk.find_type_definition(SERVICE)
        local m = td:get_method(name)
        if m:is_static() then return m:call(nil, table.unpack(a)) end
        return sdk.call_native_func(sdk.get_native_singleton(SERVICE), td, name, table.unpack(a))
    end)
end
local function save_path() return service("get_SaveMountPath") end
local function save_folder()
    if not PLAYER then S.save = "bad" return false end
    if not coop8_split_may_write(PLAYER, save_path()) then service("set_SaveMountPath", folder(PLAYER)) end
    S.save = coop8_split_may_write(PLAYER, save_path()) and "ok" or "bad"
    return S.save == "ok"
end
if COPY then
log("split screen, player " .. tostring(PLAYER) .. ": saves in " .. tostring(save_folder() and save_path() or "NO FOLDER"))
-- the last step before the disk, for slots and the system save alike (void: skipping is safe)
S.passed, S.refused = 0, 0
if not coop8_split_save_hook then
    local m = sdk.find_type_definition("app.SaveLoadManager"):get_method("SaveViaStart")
    coop8_split_save_hook = m ~= nil
    if m then
        sdk.hook(m, function()
            local s = coop8_split
            if s and s.gate and s.gate() then s.passed = s.passed + 1 return end
            if s then s.refused, s.save = (s.refused or 0) + 1, "bad" end
            return sdk.PreHookResult.SKIP_ORIGINAL
        end, function(r) return r end)
    end
end
function S.gate() return coop8_split_may_write(PLAYER, save_path()) end
end

-- What the helper and player 2's game tell each other ---------------------------------------------------------------------
local function settings()
    S.cfg = coop8_split_keep(S.cfg, coop8_split_read(safe(fs.read, "coop8_split.txt"), os.time()), PLAYER)
end
if COPY then settings() end
local function status()
    local text = "player=" .. tostring(PLAYER) .. "\nready=" .. (S.save == "ok" and 1 or 0) .. "\nsave=" .. S.save .. "\npad=" .. (S.pad or "none") .. "\n"
    local now = os.time()
    if text == S.said and now - (S.said_t or 0) < 3 then return end
    if pcall(fs.write, "coop8_split_status.txt", text .. "time=" .. now .. "\nend=1\n") then S.said, S.said_t = text, now end
end

-- The picture: the whole window, whatever its shape (the game's own way is 16:9 with bars; the camera follows the view's shape by itself),
-- the launcher's frame rate, never full screen or HDR, and with "light" low textures and shadows and faster upscaling -------------------
local scene_td, render_td = sdk.find_type_definition("via.SceneManager"), sdk.find_type_definition("via.render.Renderer")
local app_td = sdk.find_type_definition("via.Application")
local function main_view() return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), scene_td, "get_MainView") end
local function render(name, ...) return sdk.call_native_func(sdk.get_native_singleton("via.render.Renderer"), render_td, name, ...) end
local QUALITY = { texture = { "get_TextureQuality", "set_TextureQuality" }, shadow = { "get_ShadowQuality", "set_ShadowQuality" }, upscale = { "get_UpscaleType", "set_UpscaleType" } }
-- (what this game says about itself through the plugin: is it the program in front, and its window's place)
local function own_window()
    local t = "\n" .. (safe(fs.read, "coopnet_status.txt") or "")
    return t:match("\nfront=(%d)") == "1", t:match("\nwindow=([%-%d,]+)") or "-"
end
local function reading()
    local t, rc, _ = {}, render("get_RenderConfig")
    t.window, t.display, t.hdr = render("get_WindowMode"), render("get_FullScreenDisplayMode"), render("get_HDRMode") and 1 or 0
    t.view, t.fps = main_view():call("get_DisplayType"), app_td:get_method("get_MaxFps"):call(nil)
    for k, way in pairs(QUALITY) do t[k] = rc:call(way[1]) end
    _, t.place = own_window()
    return t
end
local function put(k, v)
    if k == "window" then render("set_WindowMode", v)
    elseif k == "display" then render("set_FullScreenDisplayMode", v)
    elseif k == "hdr" then render("set_HDRMode", v == 1)
    elseif k == "view" then main_view():call("set_DisplayType", v)
    elseif k == "fps" then app_td:get_method("set_MaxFps"):call(nil, v + 0.0)
    elseif k == "place" then coop8_net_command("split window " .. v)
    else render("get_RenderConfig"):call(QUALITY[k][2], v) end
end
local function picture()
    local view = main_view()
    if view and view:call("get_DisplayType") ~= 0 then view:call("set_DisplayType", 0) end
    if not COPY and render("get_WindowMode") ~= 0 then put("window", 0) log("in a window") end
    local r = sdk.get_native_singleton("via.render.Renderer")
    for _, o in ipairs({ { "get_FullScreenMode", "set_FullScreenMode" }, { "get_HDRMode", "set_HDRMode" } }) do
        if sdk.call_native_func(r, render_td, o[1]) == true then sdk.call_native_func(r, render_td, o[2], false) log(o[1]:sub(5) .. " off") end
    end
    local cfg = S.cfg
    if not cfg then return end
    if math.abs((app_td:get_method("get_MaxFps"):call(nil) or 0) - cfg.fps) > 0.5 then app_td:get_method("set_MaxFps"):call(nil, cfg.fps + 0.0) end
    S.light_tries = S.light_tries or 0
    if cfg.light and S.light_tries < 5 then
        local rc, changed = sdk.call_native_func(r, render_td, "get_RenderConfig"), false
        for _, o in ipairs({ { QUALITY.texture, 0 }, { QUALITY.shadow, 0 }, { QUALITY.upscale, 4 } }) do
            if rc:call(o[1][1]) ~= o[2] then rc:call(o[1][2], o[2]) changed = true end
        end
        if changed then S.light_tries = S.light_tries + 1 log("lighter graphics") end
    end
end
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_split_gen ~= GEN then return end
    local now = os.clock()
    if not (COPY or S.on or S.back ~= false) or now - (S.picture_t or -10) < 0.25 then return end
    S.picture_t = now
    local ok, e = pcall((COPY or S.on) and picture or S.go_back, now)
    if not ok and e ~= S.picture_e then S.picture_e = e log("picture: " .. tostring(e)) end
end)

-- (where the camera doesn't move, the game leaves our angle in it: what we wrote is never widened again)
re.on_pre_application_entry("PrepareRendering", function()
    if coop8_split_gen ~= GEN then return end
    if not (COPY or S.on) then
        -- (ours in the camera: the game's own back)
        if S.fov_wrote then
            local cam = safe(function() return main_view():call("get_PrimaryCamera") end)
            if cam and cam:get_address() == S.fov_cam and math.abs(cam:call("get_FOV") - S.fov_wrote) < 0.001 then cam:call("set_FOV", S.fov_own + 0.0) end
            S.fov_wrote, S.fov_cam, S.fov_own = nil, nil, nil
        end
        return
    end
    local ok, e = pcall(function()
        local view = main_view()
        local cam, size = view and view:call("get_PrimaryCamera"), view and view:call("get_Size")
        if not cam or not size or size.h < 1 then return end
        local fov, at = cam:call("get_FOV"), cam:get_address()
        local own = S.fov_wrote and S.fov_cam == at and math.abs(fov - S.fov_wrote) < 0.001 and S.fov_own or fov
        local want = coop8_split_view_fov(size.w / size.h, own)
        if math.abs(want - fov) > 0.0005 then cam:call("set_FOV", want + 0.0) end
        S.fov_cam, S.fov_own, S.fov_wrote = at, own, cam:call("get_FOV")
    end)
    if not ok and e ~= S.fov_e then S.fov_e = e log("camera: " .. tostring(e)) end
end)

-- Controllers: the game reads one device, its "merged" pad's, before each update of its pads. There this player's own goes in, and the
-- engine's empty one for a keyboard player and while nobody pressed a button yet. In a controller player's game the keyboard and mouse are off.
local pad_td = sdk.find_type_definition("via.hid.GamePad")
local function gamepad(name, ...) return sdk.call_native_func(sdk.get_native_singleton("via.hid.GamePad"), pad_td, name, ...) end
local function wants_pad() return S.cfg ~= nil and S.cfg.inputs[S.cfg.player] == "pad" end
local function connected()
    if S.test_devices then return S.test_devices end
    local out = {}
    for i = 0, (gamepad("getConnectingDevicesCount()") or 0) - 1 do
        local d = gamepad("getConnectingDevices(System.UInt32)", i)
        local at = d and d:call("get_DeviceIndex")
        if at then out[at] = d end
    end
    return out
end
-- the other game: is it there, and what it says about the controllers (its lobby member data; nil: not known)
function coop8_split_other()
    if S.test_other then return S.test_other() end
    local s = coop8_session and coop8_session()
    for _, m in ipairs(s and s.members_list or {}) do
        if not m.me then return true, coop8_split_pad_take("splitpad " .. (m.pads or "")) end
    end
    return false, nil
end
S.word = nil
local function claims(devices, now)
    local seen = {}
    for at, d in pairs(devices) do seen[at] = math.floor(tonumber(d:call("get_Button")) or 0) end
    if now - (S.other_t or -10) >= 0.25 then S.other_t = now S.other_here, S.other_has = coop8_split_other() end
    S.pads = coop8_split_turn(S.pads, { player = S.cfg.player, inputs = S.cfg.inputs, seen = seen, other_here = S.other_here, other_has = S.other_has, now = now, start = S.born })
    local lobby = coop8_session and coop8_session().lobby
    if lobby ~= S.word_lobby then S.word, S.word_lobby = nil, lobby end      -- (another session: said again)
    local word = coop8_split_pad_word(S.pads.has):sub(10)
    if word ~= S.word and coop8_net_command then S.word = word coop8_net_command("session me pads " .. word) end
    return seen
end
local function own_device()
    -- (also in the keyboard player's game: player 1's gives player 2 theirs)
    local mine, any = wants_pad(), S.cfg.inputs[1] == "pad" or S.cfg.inputs[2] == "pad"
    local devices = any and connected() or {}
    local seen = any and claims(devices, os.clock())
    if not mine then S.pad = "none" return nil end
    local at = S.pads.has[S.cfg.player]
    if not at then S.pad, S.pad_at = "ask", nil return nil end
    -- (the press that says whose it is isn't one in the game: from the next one on)
    if S.pad_at ~= at then
        if seen[at] & REAL ~= 0 then S.pad = "have" return nil end
        S.pad_at = at log("controller " .. at)
    end
    S.pad = "have"
    return devices[at]
end
-- What this player holds, for the mod's own menus (nil: not split screen, or not known yet: every controller, as ever)
local function deaf() return coop8_split_deaf(coop8_split_player(), S.show) end
function coop8_split_buttons()
    if not S.cfg then return nil end
    return S.device and math.floor(tonumber(safe(S.device.call, S.device, "get_Button")) or 0) or 0
end
function coop8_split_keys() return not wants_pad() and not deaf() end
local CONFIRM, CANCEL = 3786011693, 1883353458   -- (the game's own numbers for "decide" and "back")
local function hook(type_name, name, pre, post)
    local td = sdk.find_type_definition(type_name)
    local m = td and td:get_method(name)
    if m then sdk.hook(m, pre, post or function(r) return r end) else log("no " .. type_name .. "." .. name) end
end
function S.before_pads(manager)
    local pad = manager:call("get_mergedPad")
    if not S.cfg then
        if S.pad_own and pad then pad:set_field("Device", gamepad("get_MergedDevice")) S.pad_own = nil end      -- (every controller again)
        return
    end
    S.raw, S.pad_own = own_device(), not COPY or nil
    S.device = not deaf() and S.raw or nil
    local want = S.device or gamepad("get_NullDevice")
    local has = pad and pad:get_field("Device")
    if want and has and has:get_address() ~= want:get_address() then pad:set_field("Device", want) end
end
local function hooks()
    if coop8_split_pad_hook then return end
    coop8_split_pad_hook = true
    hook("app.HIDPadManager", "doUpdate", function(args)
        local s = coop8_split
        if not (s and s.before_pads) then return end
        local ok, e = pcall(s.before_pads, sdk.to_managed_object(args[2]))
        if not ok and e ~= s.pad_e then s.pad_e = e log("controllers: " .. tostring(e)) end
    end)
    hook("app.HIDManager", "get_isEnableKeyboardMouseInput", nil, function(r)
        if coop8_split_keys and not coop8_split_keys() then return sdk.to_ptr(0) end
        return r
    end)
    -- player 2's game waits on its loading screen for a button: unseen, it goes on by itself once player 1's has (S.go_on). S.go_out: the Bonuses list left
    if COPY then
        for _, m in ipairs(sdk.find_type_definition("app.GUIManager"):get_methods()) do
            if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
                sdk.hook(m, function(args)
                    local s = coop8_split
                    if not (s and (s.go_on or s.go_out)) then return end
                    local t = thread.get_hook_storage()
                    t.h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                    t.d = (s.go_on and t.h == CONFIRM or s.go_out and t.h == CANCEL) and args[4] or nil
                end, function(r)
                    local s = coop8_split
                    if not (s and (s.go_on or s.go_out)) then return r end
                    local t = thread.get_hook_storage()
                    local o = t.d and safe(sdk.to_managed_object, t.d)
                    local name = o and o:get_type_definition():get_full_name()
                    if name == "app.GUISceneLoading" and t.h == CONFIRM and s.go_on then s.go_on, s.went_on = nil, os.clock()
                    elseif name == "app.GUIBonusMenuGE" and t.h == CANCEL and s.go_out then s.go_out, s.went_out = nil, os.clock() log("the Bonuses list closed")
                    else return r end
                    return sdk.to_ptr(1)
                end)
            end
        end
    end
    -- Sound: music and voices from player 1's game only, unless "everything from both" was picked. The game gives the engine its volumes anew every
    -- frame (updateSoundOption, from the player's options): right after that these two are 0. The options themselves are never touched.
    if not COPY then return end
    coop8_split_sound_hook = true
    hook("app.WwiseManagerApp", "updateSoundOption", nil, function(r)
        local s = coop8_split
        if s and s.after_volumes then
            local ok, e = pcall(s.after_volumes)
            if not ok and e ~= s.sound_e then s.sound_e = e log("sound: " .. tostring(e)) end
        end
        return r
    end)
end

local wwise_td = sdk.find_type_definition("via.wwise.WwiseManager")
function S.after_volumes()
    if not S.cfg or S.cfg.sound == "both" then return end
    S.wwise = S.wwise or sdk.get_native_singleton("via.wwise.WwiseManager")
    if not S.wwise then return end
    sdk.call_native_func(S.wwise, wwise_td, "set_VolumeDialog", 0.0)
    sdk.call_native_func(S.wwise, wwise_td, "set_VolumeMusic", 0.0)
end
if COPY then hooks() end

-- Player 1's game: on and off (coop8_lobby.lua) -----------------------------------------------------------------------
S.io = { reading = reading, read = function() return safe(fs.read, "coop8_split_before.txt") end,
    write = function(t) return pcall(fs.write, "coop8_split_before.txt", t) end }
-- cfg: { inputs = { "keyboard", "pad" }, fps, light, sound } -> is it on
function coop8_split_begin(cfg)
    if COPY then return false end
    local c = choices(1, cfg.inputs or {}, cfg.fps, cfg.light, cfg.sound)
    if not c then return false end
    if not S.on then
        -- (a note that is still there is the truth: this game isn't back yet, or died half size)
        local before = coop8_split_before_read(S.io.read())
        if not before then
            before = safe(S.io.reading)
            if not before or not S.io.write(coop8_split_before_text(before)) or not coop8_split_before_read(S.io.read()) then log("this game's settings couldn't be noted") return false end
        end
        S.before, S.born, S.pads, S.pad_at, S.light_tries, S.hooks = before, os.clock(), nil, nil, 0, true
        log("on: player 1, " .. table.concat(c.inputs, " and "))
    end
    S.on, S.back, S.cfg = true, false, c
    return true
end
function coop8_split_end()
    if COPY or not S.on then return end
    S.on, S.cfg, S.device, S.raw, S.pads, S.pad_at, S.pad, S.show = false, nil, nil, nil, nil, nil, nil, nil
    S.back, S.back_n, S.back_ok, S.off_once = nil, {}, nil, true      -- (nil: to be looked at)
    log("off")
end
-- One look every quarter of a second until all is as it was for 2 s; then the note is emptied. Something the PC doesn't take any more (another
-- screen, no HDR) is given up after 20 tries.
local SAME_FOR, TRIES, START_AFTER = 2.0, 20, 5.0
function S.go_back(now)
    local before = S.before or coop8_split_before_read(S.io.read())
    if not before then S.back = false return end
    S.before, S.back_n = before, S.back_n or {}
    if not S.off_once and now - S.born < START_AFTER then return end      -- (just started: the game is still making its window)
    S.front_n = coop8_split_front(S.front_n, own_window())
    local front, left = S.front_n == 2, 0
    local has = S.io.reading()
    for _, o in ipairs(coop8_split_back_step(has, before, front)) do
        local n = (S.back_n[o[1]] or 0) + 1
        S.back_n[o[1]] = n
        if n == TRIES then log("couldn't be put back: " .. o[1] .. "=" .. tostring(o[2])) end
        if n < TRIES then left = left + 1 if n % 4 == 1 then put(o[1], o[2]) end end
    end
    if has.window ~= before.window and before.window == 1 and not front then left = left + 1 end
    if left > 0 then S.back_ok = nil return end
    S.back_ok = S.back_ok or now
    if now - S.back_ok < SAME_FOR then return end
    S.io.write("") S.back, S.before = false, nil
    log("everything is as it was before")
end

-- Player 2 from the lobby: the steps above, for real. W.want is the lobby's picks, W.st where it stands.
S.lobby = old and old.lobby or { want = { on = false, press = 0 } }
local W = S.lobby
function coop8_split_phase() return W.st and W.st.phase or "off", W.st and W.st.msg end
-- is the session the two games' own (split screen's; also while player 2's game is gone and player 1 has the whole screen)
function coop8_split_linked() return COPY or (W.st ~= nil and W.st.link == true) end
function coop8_split_helper() return W.helper end
-- (the helper is there, and this isn't player 2's game)
local function plugin_says()
    local now = os.clock()
    if not W.status or now - (W.status_t or -10) >= 1.0 then W.status, W.status_t = "\n" .. (safe(fs.read, "coopnet_status.txt") or ""), now end
    return W.status
end
function coop8_split_ready() return not COPY and plugin_says():find("\nsplitHelper=1") ~= nil end
-- cfg = { inputs, screen, fps, light }
function coop8_split_add(cfg)
    if COPY then return false end
    W.cfg = { inputs = cfg.inputs, screen = cfg.screen, fps = cfg.fps, light = cfg.light, sound = "p1" }
    W.want.on, W.want.press = true, W.want.press + 1
    return true
end
function coop8_split_again() return W.cfg ~= nil and coop8_split_add(W.cfg) end
function coop8_split_remove() W.want.on, W.want.press = false, W.want.press + 1 end
function coop8_split_look() W.look_t = os.clock() end      -- (the page is open: called as it is drawn)
-- The scripts were reset while player 2 plays: the plugin's session is still the two games' own, and what was asked last is on the disk. (Only
-- the running plugin counts, not what one from before left behind: its clock goes on)
local function pick_up()
    local at = plugin_says():match("\ntime=([%d:]+)")
    W.first = W.first or { at = at, t = os.clock() }
    if W.first.at == at then
        if os.clock() - W.first.t > 4.0 then W.picked = true end
        return
    end
    W.picked = true
    if not W.status:find("\nsplit=1") then return end
    local w = coop8_split_want_read(safe(fs.read, "coop8_split_want.txt"))
    if not w or w.ask ~= "two" then coop8_net_command("split off") return end
    log("player 2 is still there")
    W.cfg, W.want.on, W.want.press = w.cfg, true, W.want.press + 1
    W.cfg.sound = "p1"
    W.st = { phase = "starting", id = w.id, ask = "two", had = true, press = W.want.press, tries = 0, heard = os.time(), since = os.time(), half = true, link = true }
    if not coop8_split_begin(W.cfg) then coop8_split_remove() end
end
local function lobby_step()
    if not W.picked and not W.st then pick_up() end
    W.want.look = W.look_t ~= nil and os.clock() - W.look_t < 2.0
    if not W.st and W.want.press == 0 and not W.want.look then return end
    W.want.linked = plugin_says():find("\nsplit=1") ~= nil
    W.helper = coop8_split_helper_read(safe(fs.read, "coop8_split_helper.txt"))
    local was, now = W.st, os.time()
    local st = coop8_split_step(was, W.want, W.helper, now)
    if st.half and not (was and was.half) and not coop8_split_begin(W.cfg) then
        -- (nothing is shrunk that couldn't be put back)
        W.want.on, st = false, was or coop8_split_step(nil, { on = false, press = W.want.press }, nil, now)
        st.phase, st.msg, st.press = "failed", "This game's settings couldn't be noted, so nothing was changed.", W.want.press
        W.st = st
        return
    end
    if not st.half and was and was.half then coop8_split_end() end
    if st.link ~= (was ~= nil and was.link == true) then coop8_net_command(st.link and "split on" or "split off") end
    W.st = st
    if was and was.phase ~= st.phase or not was and st.phase ~= "off" then log("player 2: " .. st.phase .. (st.msg and " (" .. st.msg .. ")" or "")) end
    if not st.ask then return end
    local half = st.half and S.on and render("get_WindowMode") == 0
    local text = coop8_split_want_text(st, W.cfg or { inputs = { "keyboard", "pad" }, screen = "stacked", fps = 60 }, half, S.show)
    if (text ~= W.said or st.start) and pcall(fs.write, "coop8_split_want.txt", text) then W.said = text end
    if st.start then coop8_net_command("split helper") end
end

-- What the screen shows, ten times a second: each game says where it stands, player 1's decides (coop8_split_screen), the helper moves the windows -----
local SEEN = { t = -100 }
local function drawn(scene, name)
    local go = safe(scene.call, scene, "findGameObject(System.String)", name)
    return go ~= nil and safe(go.call, go, "get_DrawSelf") == true, go
end
local OVER_FOR = 1.0            -- (a screen over the menu for that long waits for its player; the mod's own starts pass through some)
local function where(now, other)
    local o = { now = now, born = S.born, seen = SEEN.any, last = SEEN.state, last_t = SEEN.state_t }
    local H, stm = sdk.find_type_definition("app.SaveLoadHelper"):get_method("IsNowLoad"), sdk.get_managed_singleton("app.SceneTransitionManager")
    o.loading = safe(H.call, H, nil) == true or stm ~= nil and safe(stm.call, stm, "get_isRunningTransition") == true
    if not o.loading then
        o.play = coop8_in_play ~= nil and coop8_in_play() == true
        o.scene = coop8_cutscene_running ~= nil and coop8_cutscene_running(now) == true
        local films = sdk.get_managed_singleton("app.MovieManagerApp")
        o.film = films ~= nil and safe(films.call, films, "get_IsPlayingFullScreenMovie") == true
        if not o.play then
            local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
            -- (the expansion's own menus: a menu too, and picking a character there to follow player 1 is a question)
            local M = coop8_mercs_menu ~= nil and safe(coop8_mercs_menu) == true
            if M or coop8_rose_menu ~= nil and safe(coop8_rose_menu) == true then
                local phase = M and coop8_mercs and coop8_mercs.go and coop8_mercs.go.phase
                o.menu, o.ask, o.busy = true, phase == "pick", phase ~= nil
            elseif scene then
                o.menu, o.title = drawn(scene, "GUIMainMenu"), drawn(scene, "GUITitle")
                if o.menu then
                    if now - (SEEN.over_t or -10) >= 0.5 then
                        SEEN.over_t = now
                        local over = coop8_lobby_screens_over and coop8_lobby_screens_over()
                        SEEN.over_name = over
                        SEEN.over_since = over and over ~= "GUISceneLoading" and (SEEN.over_since or now) or over == nil and SEEN.over_since or nil
                    end
                    o.over = SEEN.over_since ~= nil and now - SEEN.over_since >= OVER_FOR
                end
            end
        end
    end
    if COPY then
        if o.menu and coop8_lobby_under_way then
            local way = coop8_lobby_under_way()
            o.ask, o.busy = o.ask or way == "ask", o.busy or way == "start"
        end
        if o.play then SEEN.played = true elseif other == "menu" or other == "ask" then SEEN.played = nil end
        SEEN.idle = o.menu and not o.ask and not o.busy and (other == "play" or other == "scene") and (SEEN.idle or now) or nil
        o.alone = coop8_split_left(SEEN.played == true, SEEN.idle, now)
    end
    if not o.menu then SEEN.over_since, SEEN.over_t, SEEN.over_name = nil, nil, nil end
    if o.menu or o.play or o.scene then SEEN.any = true end
    SEEN.title = o.title and not o.menu and not o.loading and (SEEN.title or now) or nil
    local state = coop8_split_at(o)
    if o.loading or o.menu or o.scene or o.play or o.film and state == "scene" then SEEN.state, SEEN.state_t = state, now end
    return state
end
-- the other game's member data, read anew each time (coop8_session's own reading is for the menus: every 2 s while playing)
local function mate()
    local t = {}
    for k, v in ("\n" .. (safe(fs.read, "coopnet_session.txt") or "")):gmatch("\n(%w+)=([^\r\n]*)") do t[k] = v end
    if t.type ~= "local" then return nil, t end
    for _, m in ipairs(coop8_lobby_members_parse and coop8_lobby_members_parse(t) or {}) do if not m.me then return m, t end end
    return nil, t
end
-- Player 2's game while it isn't on the screen: past the title, Ready, and on from the loading screen, all by itself
local function by_itself(now, state, other)
    if S.show ~= 1 then
        if S.show == 2 and S.was_show ~= 2 and coop8_lobby_set_ready then coop8_lobby_set_ready(false) end
        S.go_on, S.go_out = nil, nil
        return
    end
    if SEEN.title and now - SEEN.title >= 1.5 and now - (S.title_t or -10) >= 2.0 then
        S.title_t = now
        local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        local _, go = drawn(scene, "GUITitle")
        local t = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.GUITitle"))
        log("past the title: " .. tostring(t ~= nil and pcall(t.call, t, "onMainMenu")))
    end
    if state == "menu" and now - (S.ready_t or -10) >= 2.0 and coop8_lobby_ready and not coop8_lobby_ready() and coop8_session().state == "joined" and coop8_lobby_menu_settled() then
        S.ready_t = now
        coop8_lobby_set_ready(true)
    end
    S.go_out = coop8_split_closes(S.show, SEEN.over_name) and now - (S.went_out or -10) >= 1.5 or nil
    S.go_on = state == "load" and other ~= nil and other ~= "load" and now - (S.went_on or -10) >= 1.5 or nil
end
local PAD_B = 262144 | 128
local function takes_back()     -- player 1, while player 2's game has the whole screen: Esc or B (their game doesn't hear them, so read here)
    local down
    if S.cfg.inputs[1] == "keyboard" then down = safe(reframework.is_key_down, reframework, 0x1B) == true
    else down = S.raw ~= nil and math.floor(tonumber(safe(S.raw.call, S.raw, "get_Button")) or 0) & PAD_B ~= 0 end
    local was = W.back_down
    W.back_down = down
    return down and was == false
end
function coop8_split_show() return S.show end
-- (both on one screen: false with a monitor each, and in every other session)
function coop8_split_one_screen() return coop8_split_linked() and (COPY and not S.apart or not COPY and W.cfg ~= nil and W.cfg.screen ~= "monitors") end
-- can player 2's lobby be shown now?
function coop8_split_can_pick() return not COPY and S.on and W.cfg.screen ~= "monitors" and W.st ~= nil and W.st.phase == "on" and (W.two == "menu" or W.two == "ask") end
function coop8_split_pick() W.own_act, W.back_down, W.kept = "ask", nil, nil end
-- (player 2 plays with a controller, and theirs isn't there or not known yet)
local function two_mute() return S.cfg ~= nil and S.cfg.inputs[2] == "pad" and S.pads ~= nil and S.pads.has[2] == nil end
local function view_step(now)
    if not (COPY or S.on) then W.view, W.own, W.two, S.scr = nil, nil, nil, nil return end
    local m, t = mate()
    local other, said = coop8_split_scr_take(m and m.scr)
    local state = where(now, other)
    if COPY then
        S.apart = said == 3
        S.was_show, S.show = S.show, S.apart and 0 or said
        by_itself(now, state, other)
    else
        if not (W.st and W.st.phase == "on") then other = nil end      -- (a game that closed stays in the session for some seconds)
        W.two = other
        local back = false
        if S.show == 2 then back = takes_back() else W.back_down = nil end
        if other ~= "ask" then W.kept = nil elseif back then W.kept = true end
        W.own = coop8_split_own(W.own, W.own_act or W.own and back and "back" or nil, m ~= nil and m.ready, now)
        W.own_act = nil
        W.view = coop8_split_settle(W.view, coop8_split_screen(state, other, W.own ~= nil, W.kept or two_mute()), now)
        W.apart = W.cfg ~= nil and W.cfg.screen == "monitors"
        local show = W.apart and 0 or W.view.v
        if show ~= S.show then log("the screen: " .. (show == 0 and "split" or "player " .. show) .. " (" .. state .. ", " .. tostring(other) .. ")") W.step_t = nil end
        S.show = show
    end
    local word = coop8_split_scr_word(state, not COPY and (W.apart and 3 or S.show) or nil)
    if t.lobby ~= S.scr_lobby then S.scr, S.scr_lobby = nil, t.lobby end
    if word ~= S.scr and t.type == "local" and coop8_net_command then S.scr = word coop8_net_command("session me scr " .. word) end
end

-- Text in the middle of this half ------------------------------------------------------------------------------------
local font
local function notice(lines)
    local size = imgui.get_display_size and safe(imgui.get_display_size)
    if not size then return end
    if font == nil then
        font = safe(imgui.load_font, nil, math.floor(26 * math.max(0.8, math.min(2.2, size.y / 1080)))) or false
        S.font_t = os.clock()
    end
    local pushed = font and os.clock() - S.font_t > 1.0 and pcall(imgui.push_font, font)
    -- (in a half: the middle. On the whole screen there may be a message of the game's in the middle: under it)
    local y = size.y * (S.show == coop8_split_player() and 0.86 or 0.42)
    for _, s in ipairs(lines) do
        local w = safe(imgui.calc_text_size, s)
        local x = (size.x - (w and w.x or #s * 12)) / 2
        pcall(draw.text, s, x + 1, y + 1, 0xC0000000)
        pcall(draw.text, s, x, y, 0xFFE8E8E8)
        y = y + (w and w.y or 26) * 1.4
    end
    if pushed then pcall(imgui.pop_font) end
end
re.on_frame(function()
    if coop8_split_gen ~= GEN then return end
    local now = os.clock()
    if now - (S.look_t or -10) >= 1.0 then
        S.look_t = now
        if COPY then save_folder() settings() status() end
    end
    if now - (S.view_t or -10) >= 0.1 then
        S.view_t = now
        local ok, e = pcall(view_step, now)
        if not ok and e ~= S.view_e then S.view_e = e log("the screen: " .. tostring(e)) end
    end
    if not COPY and now - (W.step_t or -10) >= 0.25 then
        W.step_t = now
        local ok, e = pcall(lobby_step)
        if not ok and e ~= W.e then W.e = e log("player 2: " .. tostring(e)) end
    end
    if S.hooks_t == nil or now - S.hooks_t >= 1.0 then
        S.hooks_t = now
        if S.hooks and not COPY then S.hooks = nil hooks() end
    end
    if not (COPY or S.on) then return end
    if S.cfg then S.cfg_t = now end
    local lines = coop8_split_says(coop8_split_player(), S.save, S.cfg, S.pad, S.pads and S.pads.has[1], now - (S.cfg_t or S.born),
        COPY and S.show == 2 or not COPY and S.show == 1 and W.two ~= nil and two_mute())
    if #lines > 0 then notice(lines) end
end)
