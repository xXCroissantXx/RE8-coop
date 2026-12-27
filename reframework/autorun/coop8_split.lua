-- coop8_split.lua: village-coop, split screen: two games on one PC, each with half the screen (docs/superpowers/specs/2026-12-26-split-screen-design.md).
-- Only in the private copies of the game that split-screen.ps1 makes: data/coop8_split_copy.txt ("player=1" or "player=2") says this folder is one.
-- Without it this script hooks nothing and changes nothing. The launcher's choices are in data/coop8_split.txt, written before each start and
-- every 5 s; what this game says back is in data/coop8_split_status.txt.
-- Saves: a copy uses its own folder (Steam's remote/win64_save_split<player>), set as this script loads, and nothing is ever written
-- unless the game says at that moment that it is that folder - whatever the launcher does, also when somebody opens the copy by hand.
-- The way in the game (display type, one controller for a game, own save folder) is as in kingkiller1195's re7mp (MIT), found again for Village.
-- Pure: coop8_split_marker(text) -> 1, 2 or nil; _read(text, now) -> settings or nil; _keep(have, new, player) -> settings; _may_write(player, path) -> bool
local GEN = (coop8_split_gen or 0) + 1
coop8_split_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_split] " .. tostring(msg)) end end

local FRESH_FOR, FPS_MIN, FPS_MAX = 30, 30, 120
function coop8_split_marker(text)
    if type(text) ~= "string" then return nil end
    return tonumber(text:match("^player=([12])%s*$"))
end
local function folder(player) return "./win64_save_split" .. player end
function coop8_split_may_write(player, path)
    return (player == 1 or player == 2) and path == folder(player)
end
-- (every line there, the last one "end=1": a file read while it is written doesn't count)
function coop8_split_read(text, now)
    if type(text) ~= "string" then return nil end
    local t = {}
    for k, v in text:gmatch("(%w+)=([^\r\n]*)") do t[k] = v end
    local at, player = tonumber(t.time), tonumber(t.player)
    if t.v ~= "1" or t["end"] ~= "1" or not at or math.abs(now - at) > FRESH_FOR or not (player == 1 or player == 2) then return nil end
    local inputs, keyboards = {}, 0
    for w in (t.inputs or ""):gmatch("[^,]+") do
        if w ~= "keyboard" and w ~= "pad" then return nil end
        if w == "keyboard" then keyboards = keyboards + 1 end
        inputs[#inputs + 1] = w
    end
    if keyboards > 1 or #inputs ~= 2 then return nil end
    local fps = math.floor(tonumber(t.fps) or 60)
    if fps <= 0 then fps = 60 end
    return { player = player, players = #inputs, inputs = inputs, fps = math.max(FPS_MIN, math.min(FPS_MAX, fps)), light = t.light == "1",
        sound = t.sound == "both" and "both" or "p1" }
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
function coop8_split_says(player, save, cfg, pad, first_has, secs)
    if save == "bad" then return { "This game can't reach its split-screen saves. Nothing will be saved.", "Close both games and start again from Split screen." } end
    if not cfg then
        if secs < 5 then return {} end
        return { "This is player " .. tostring(player) .. "'s split-screen game.", "Close it and start both games with Split screen.cmd." }
    end
    if pad ~= "ask" then return {} end
    if player == 2 and cfg.inputs[1] == "pad" and not first_has then return { "Player 1 first." } end
    return { "Player " .. player .. ": press any button on your controller" }
end

-- This folder: a copy or not -----------------------------------------------------------------------------------------
local marker = safe(fs.read, "coop8_split_copy.txt")
if type(marker) ~= "string" then marker = "" end
local PLAYER = coop8_split_marker(marker)
local COPY = marker ~= ""                       -- (a marker nobody can read: still a copy, and it saves nowhere)
local old = coop8_split
coop8_split = { save = "wait", cfg = old and old.cfg or nil, pads = old and old.pads or nil, pad_at = old and old.pad_at or nil, born = old and old.born or os.clock() }
local S = coop8_split
function coop8_split_on() return COPY end
function coop8_split_player() return PLAYER end
function coop8_split_cfg() return S.cfg end
if not COPY then return end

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

-- What the launcher and this game tell each other ---------------------------------------------------------------------
local function settings()
    S.cfg = coop8_split_keep(S.cfg, coop8_split_read(safe(fs.read, "coop8_split.txt"), os.time()), PLAYER)
end
settings()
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
local function picture()
    local view = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), scene_td, "get_MainView")
    if view and view:call("get_DisplayType") ~= 0 then view:call("set_DisplayType", 0) end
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
        for _, o in ipairs({ { "get_TextureQuality", "set_TextureQuality", 0 }, { "get_ShadowQuality", "set_ShadowQuality", 0 }, { "get_UpscaleType", "set_UpscaleType", 4 } }) do
            if rc:call(o[1]) ~= o[3] then rc:call(o[2], o[3]) changed = true end
        end
        if changed then S.light_tries = S.light_tries + 1 log("lighter graphics") end
    end
end
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_split_gen ~= GEN then return end
    local now = os.clock()
    if now - (S.picture_t or -10) < 0.25 then return end
    S.picture_t = now
    local ok, e = pcall(picture)
    if not ok and e ~= S.picture_e then S.picture_e = e log("picture: " .. tostring(e)) end
end)

-- (where the camera doesn't move, the game leaves our angle in it: what we wrote is never widened again)
re.on_pre_application_entry("PrepareRendering", function()
    if coop8_split_gen ~= GEN then return end
    local ok, e = pcall(function()
        local view = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), scene_td, "get_MainView")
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
local function wants_pad() return S.cfg ~= nil and S.cfg.inputs[PLAYER] == "pad" end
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
    S.pads = coop8_split_turn(S.pads, { player = PLAYER, inputs = S.cfg.inputs, seen = seen, other_here = S.other_here, other_has = S.other_has, now = now, start = S.born })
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
    local at = S.pads.has[PLAYER]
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
function coop8_split_buttons()
    if not S.cfg then return nil end
    return S.device and math.floor(tonumber(safe(S.device.call, S.device, "get_Button")) or 0) or 0
end
function coop8_split_keys() return not wants_pad() end
local function hook(type_name, name, pre, post)
    local td = sdk.find_type_definition(type_name)
    local m = td and td:get_method(name)
    if m then sdk.hook(m, pre, post or function(r) return r end) else log("no " .. type_name .. "." .. name) end
end
function S.before_pads(manager)
    if not S.cfg then return end
    S.device = own_device()
    local pad = manager:call("get_mergedPad")
    local want = S.device or gamepad("get_NullDevice")
    local has = pad and pad:get_field("Device")
    if want and has and has:get_address() ~= want:get_address() then pad:set_field("Device", want) end
end
if not coop8_split_pad_hook then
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
end

-- Sound: music and voices from player 1's game only, unless "everything from both" was picked. The game gives the engine its volumes anew every
-- frame (updateSoundOption, from the player's options): right after that these two are 0. The options themselves are never touched.
local wwise_td = sdk.find_type_definition("via.wwise.WwiseManager")
function S.after_volumes()
    if PLAYER == 1 or not S.cfg or S.cfg.sound == "both" then return end
    S.wwise = S.wwise or sdk.get_native_singleton("via.wwise.WwiseManager")
    if not S.wwise then return end
    sdk.call_native_func(S.wwise, wwise_td, "set_VolumeDialog", 0.0)
    sdk.call_native_func(S.wwise, wwise_td, "set_VolumeMusic", 0.0)
end
if not coop8_split_sound_hook then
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
    local y = size.y * 0.42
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
        save_folder() settings() status()
    end
    if S.cfg then S.cfg_t = now end
    local lines = coop8_split_says(PLAYER, S.save, S.cfg, S.pad, S.pads and S.pads.has[1], now - (S.cfg_t or S.born))
    if #lines > 0 then notice(lines) end
end)
