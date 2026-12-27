-- coop8_lobbyscene.lua: where the co-op lobby is shown: the castle's main hall, loaded behind the main menu while the
-- lobby is up, and gone again after. (Owner 2026-12-21: the lobby's characters on flat ground, in the castle's main
-- room. Before, they stood on the snowy path by the menu's field, which slopes: feet in the ground.)
--
-- Measured on bot B 2026-12-21 (the main menu, no save loaded):
--   * the menu's scene holds the game's chapters as folders, all off: "Chapter" > "Chapter2_2" (the castle) > one
--     folder per room. via.Folder.activate loads one; a parent has to be active first. The hall's two rooms
--     (st11_016_MainHall_In2F: the room; st11_017_MainHall_Pr2F: what stands in it) are active 0.3 s after asking,
--     at the game's own coordinates (floor y -8.70, x -70..-48, z -37..-20);
--   * its lamps are in "Chapter2_2_Light/Area02_time/Area02_morning/st11_017_MainHall_Pr2F" (15 lights, 2 cube
--     maps). They are there once Chapter2_2_Light is active but not drawn: in the game that folder's DrawSelf is
--     switched by where the player is. Set true here; the folder goes with the chapter's. The same for the room's
--     light probes ("Area02_Probe_morning/st11_016_MainHall_In2F"): without them the hall had only the menu's cold
--     outdoor light and its dark things read as flat grey (owner 2026-12-21: "some texture is missing from the armor
--     statue"; up close its texture was all there);
--   * the hall's light (owner 2026-12-21, of the hall with the menu's lights left on: "still looks a little too
--     light"). The menu's own outdoor light - its moon (a directional light), sky light and light probes, under
--     "MainMenu/MainMenu_<time>/Light/<x>/Area01_Common_<time>" and ".../MainMenu_probe_<time>" - lit the hall on top
--     of its lamps: cold and flat. Those two folders aren't drawn while the hall is up (DrawSelf, set back after).
--     Alone, the hall's lamps then read near black: the menu's exposure is an outdoor one (tone mapping EV 3, white
--     point 7-15; in the castle the game has white point 2-5). The camera's via.render.ToneMapping is given the
--     castle's white point and EV 0.8 (chosen by screenshots: warm, the chandelier's light on everyone) just before
--     BeginRendering each frame; the game's app.ToneMapController writes its own values back every late update, so
--     the frame after we stop the menu has its own again. Where the menu's light folders aren't found (another time
--     of day laid out differently), nothing of this is done: the menu's light and exposure stay, as before;
--   * the light on the characters (owner 2026-12-21, of the warm hall: "rose looks a little over exposed the front
--     lighting should maybe be a bit softer"). None of the hall's 12 lamps, the castle's sun or the camera's assist
--     light changed her brightness when switched off (measured on screenshots); the room's light probes did (off:
--     her picture's mean 66 -> 27, the hall behind her unchanged: its own light is baked). Their strength
--     (via.render.LightProbes Intensity, 1.0) is set to 0.75 while the hall is up: softer on everyone, the hall as it
--     was. The object is made anew with each load of the chapter's folder (a new address, 1.0 again), and is set back
--     before the folder goes all the same;
--   * the menu's snow is one object, "effect_snow", that follows the camera: it snowed in the hall. Its DrawSelf is
--     set false while the hall is up and true again after (a draw flag of a game object: nothing else is changed);
--   * Chapter2_2 active also switches on what that chapter keeps on (its character and item pools): they were up
--     for 10 minutes at the menu without harm, and go with the chapter's folder;
--   * deactivate on Chapter2_2 takes everything of it out of the scene within a frame (2273 -> 1258 transforms).
--
-- The game starting (SceneTransitionManager.request...Jump: New Game, a load, the guest's start) with the hall still
-- up would load its own chapters over ours: every such request is hooked, and the hall is let go in that call, before
-- the game does anything. "Chapter" itself is then left as it is (the story wants it on; a bonus wants it off, and gets
-- it so); at the menu it is put back off, as it was found.
--
--   coop8_lobbyscene_use(on)     coop8_stage.lua, each frame the lobby's scene shows (on) and once when it goes (off)
--   coop8_lobbyscene_place()     the hall's place for the stage ({ x, y, z, cam_up, ... }) once it is ready, else nil
--                                (the stage then stands everyone by the menu's path, as before)
--   coop8_lobbyscene_busy()      true while the hall is loading (coop8_lobbyui.lua keeps the screen black)
--   coop8_lobbyscene_state()     (tests) { state = off | loading | ready | failed, waiting, snow_hidden, chapters_ours,
--                                menu_lights_off }
--   coop8_lobbyscene_on_jump(n)  what the hook runs
--   coop8_lobbyscene_block       (tests) true: the hall can't be loaded
local GEN = (coop8_lobbyscene_gen or 0) + 1
coop8_lobbyscene_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_lobbyscene] " .. tostring(msg)) end end

local CHAPTERS = "Chapter"
local C = "Chapter/Chapter2_2"
local LIGHT = C .. "/Chapter2_2_Light"
local LAMPS = LIGHT .. "/Area02_time/Area02_morning/st11_017_MainHall_Pr2F"
local ROOM = "st11_016_MainHall_In2F"
local PROBES = LIGHT .. "/Area02_time/Area02_morning/Area02_Probe_morning/" .. ROOM
local STEPS = { CHAPTERS, C, C .. "/st11_Env/" .. ROOM, C .. "/st11_Env/st11_017_MainHall_Pr2F", LIGHT, LAMPS }
local LOAD_WAIT = 8.0           -- s for the hall, then the menu's own path
local ASK_EVERY = 1.0           -- s between two asks for the same folder
local SETTLE = 0.25             -- s the room is there before it is shown
local JUMP_HOLD = 5.0           -- s after the game was asked to start: nothing is loaded
local USE_FOR = 0.5             -- s a "use" from the stage lasts (it says so each frame)
local SOFT = 0.75               -- the hall's light probes' strength while the lobby is there (theirs: 1.0)
-- the camera's tone mapping while the hall shows with its own light only (setters of via.render.ToneMapping)
local TONE = { set_EV = 0.8, set_MinWhitePoint = 2.0, set_MaxWhitePoint = 5.0 }
-- The view (bot B 2026-12-21, by screenshots): from the middle of the hall towards the double door, everyone on the
-- open floor 3.4 m ahead. Read by coop8_stage.lua as its TUNE is.
local PLACE = { x = -59.04, y = -8.70, z = -29.04, ox = 0.0, oz = 0.0, cam_up = 1.33, cam_yaw = -90.0, cam_pitch = -3.0, fov = 50.0,
    dist = 3.4, dist_more = 0.4, lateral = 0.75, lateral_more = -0.05, spacing = 0.9, dy = 0.0, rise = 0.0, sink = 0.0,
    ground = "^" .. ROOM .. "$" }

local S = coop8_lobbyscene_data or { state = "off" }
coop8_lobbyscene_data = S
S.asked = S.asked or {}

local function scene()
    return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
end
local function find(path)
    local sc = scene()
    local f = sc and sc:call("get_FirstFolder")
    local i = 0
    for name in path:gmatch("[^/]+") do
        i = i + 1
        if i > 1 then f = f and f:call("get_Child") end
        local n = 0
        while f and n < 400 and f:call("get_Name") ~= name do f = f:call("get_Next") n = n + 1 end
        if not f then return nil end
    end
    return f
end
local function up(f) return f ~= nil and (f:call("get_Active") == true or f:call("get_Activating") == true) end
local function starting()
    if coop8_in_play and coop8_in_play() then return true end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return stm ~= nil and safe(stm.call, stm, "get_isRunningTransition") == true
end
local function snow(show)
    if show and not S.snow_hidden then return end
    local sc = safe(scene)
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", "effect_snow")
    if show then
        if go then pcall(go.call, go, "set_DrawSelf", true) end
        S.snow_hidden = false
    elseif go and safe(go.call, go, "get_DrawSelf") == true then
        pcall(go.call, go, "set_DrawSelf", false)
        S.snow_hidden = true
    end
end
-- The menu's own lights and light probes (the folders named above, under the menu's active time of day): not drawn
-- while the hall is up. Kept by path: a reload finds them again.
local function menu_lights(show)
    if show then
        for _, p in ipairs(S.menu_lights or {}) do
            local f = safe(find, p)
            if f then pcall(f.call, f, "set_DrawSelf", true) end
        end
        S.menu_lights = nil
        return
    end
    if S.menu_lights then return end
    local paths, kinds, n_kinds = {}, {}, 0
    S.menu_lights = paths               -- (from the start: an error halfway still finds what was switched off)
    local m = find("MainMenu")
    local k = m and m:call("get_Child")
    while k do
        local time = k:call("get_Name")
        if time ~= "MainMenuEnv" and k:call("get_Active") == true then
            local l = k:call("get_Child")
            while l and l:call("get_Name") ~= "Light" do l = l:call("get_Next") end
            local a = l and l:call("get_Child")
            while a do
                local b = a:call("get_Child")
                while b do
                    local n = b:call("get_Name")
                    if (n:find("^Area01_Common") or n:find("^MainMenu_probe")) and b:call("get_DrawSelf") == true then
                        b:call("set_DrawSelf", false)
                        paths[#paths + 1] = "MainMenu/" .. time .. "/Light/" .. a:call("get_Name") .. "/" .. n
                        local kind = n:find("^Area01") and "lights" or "probes"
                        if not kinds[kind] then kinds[kind], n_kinds = true, n_kinds + 1 end
                    end
                    b = b:call("get_Next")
                end
                a = a:call("get_Next")
            end
        end
        k = k:call("get_Next")
    end
    if n_kinds >= 2 then return end
    -- (not both the lights and the probes found: the menu's light stays whole, and its exposure with it)
    menu_lights(true)
    log("the menu's lights weren't found (" .. n_kinds .. " of 2): the hall keeps the menu's light")
end
-- The hall's light probes (what lights the characters): softer while the lobby is up, as found again before it goes.
-- Written from what was found, once per load (never from the current value: nothing compounds).
local function probes(soft)
    if not soft and not S.probes_was then return end
    local sc = scene()
    local list = sc and coop8_elements and coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.render.LightProbes"))) or {}
    local was = soft and {} or S.probes_was
    for _, c in ipairs(list) do
        local go = c:call("get_GameObject")
        local f = go and go:call("get_Folder")
        if f and f:call("get_Path") == PROBES then
            local name = go:call("get_Name")
            if soft then
                was[name] = c:call("get_Intensity")
                c:call("set_Intensity", was[name] * SOFT)
            elseif was[name] then
                c:call("set_Intensity", was[name] + 0.0)
            end
        end
    end
    S.probes_was = soft and was or nil
end
local function tone()
    local cam = sdk.get_primary_camera()
    local go = cam and cam:call("get_GameObject")
    local tm = go and go:call("getComponent(System.Type)", sdk.typeof("via.render.ToneMapping"))
    if not tm then return end
    for k, v in pairs(TONE) do tm:call(k, v + 0.0) end
end
-- the chapter's folder off (everything of the hall with it), the snow and the menu's light back
local function release()
    snow(true)
    menu_lights(true)
    local ok, err = pcall(probes, false)
    if not ok then S.probes_was = nil log("the hall's probes: " .. tostring(err)) end
    local f = safe(find, C)
    if up(f) then pcall(f.call, f, "deactivate") end
    S.asked = {}
end
local function off(why)
    if S.state == "off" then return end
    release()
    S.state, S.waiting = "off", nil
    S.close_chapters = S.chapters_ours == true
    log("the hall is let go (" .. tostring(why) .. ")")
end
local function fail(why)
    release()
    S.state, S.waiting = "failed", nil
    S.close_chapters = S.chapters_ours == true
    log("the castle's hall can't be shown (" .. tostring(why) .. "): the lobby stands by the menu's path")
end

function coop8_lobbyscene_use(on)
    if on then S.use_t = os.clock() else S.use_t = nil end
end
function coop8_lobbyscene_place() return S.state == "ready" and PLACE or nil end
function coop8_lobbyscene_busy() return S.state == "loading" end
function coop8_lobbyscene_state()
    return { state = S.state, waiting = S.waiting, snow_hidden = S.snow_hidden == true, chapters_ours = S.chapters_ours == true,
        menu_lights_off = S.menu_lights ~= nil }
end
function coop8_lobbyscene_on_jump(what)
    if S.state == "off" then return end
    release()
    S.state, S.waiting = "off", nil
    -- (a bonus - Shadows of Rose, The Mercenaries - wants the story's chapters off, as the menu has them: left on, her new game
    -- began in the main story, in Ethan's house. Lobby and hall up, 2026-12-26)
    if S.chapters_ours and tostring(what) == "requestBonusContentJump" then
        local f = safe(find, CHAPTERS)
        if up(f) then pcall(f.call, f, "deactivate") end
        S.chapters_ours = false
    end
    S.close_chapters = S.chapters_ours == true        -- (done only if we are still at the menu after the hold)
    S.hold_until = os.clock() + JUMP_HOLD
    log("the hall is let go: the game starts (" .. tostring(what) .. ")")
end

local function load_step(now)
    for i, p in ipairs(STEPS) do
        local f = find(p)
        if not f then S.waiting = p return false end
        if f:call("get_Active") ~= true then
            if f:call("get_Activating") ~= true and now - (S.asked[p] or -100) > ASK_EVERY then
                S.asked[p] = now
                f:call("activate")
            end
            S.waiting = p
            return false
        end
    end
    -- the room itself is in the scene
    local go = scene():call("findGameObject(System.String)", ROOM)
    if not go then S.waiting = ROOM return false end
    S.waiting = nil
    return true
end
local function frame(now)
    local wanted = S.use_t ~= nil and now - S.use_t < USE_FOR and now >= S.use_t
    local start = starting()
    if start and S.chapters_ours and S.state == "off" then S.chapters_ours, S.close_chapters = false, false end    -- the game's now
    if S.state ~= "off" and (not wanted or start) then off(start and "the game is starting" or "the lobby went") end
    if S.state == "off" then
        -- "Chapter" back off, as it was found: at the menu only, once the castle's folder is out
        if S.close_chapters and not start and now >= (S.hold_until or 0) and not wanted then
            local c, f = safe(find, C), safe(find, CHAPTERS)
            if not up(c) then
                if up(f) then pcall(f.call, f, "deactivate") end
                S.close_chapters, S.chapters_ours = false, false
            end
        end
        if not wanted or start or now < (S.hold_until or 0) then return end
        if coop8_lobbyscene_block == true then S.state = "failed" log("the hall is blocked (a test)") return end
        local f = find(CHAPTERS)
        if not f then S.state = "failed" log("no chapters in this scene: the lobby stands by the menu's path") return end
        if not up(f) then S.chapters_ours = true end
        S.close_chapters = false
        S.state, S.t0, S.ready_t, S.asked = "loading", now, nil, {}
    end
    if S.state == "loading" then
        if coop8_lobbyscene_block == true then return fail("blocked (a test)") end
        local ok, done = pcall(load_step, now)
        if not ok then return fail(done) end
        if done then
            S.ready_t = S.ready_t or now
            if now - S.ready_t >= SETTLE then
                for _, p in ipairs({ LAMPS, PROBES }) do
                    local f = find(p)
                    if f then pcall(f.call, f, "set_DrawSelf", true) end
                end
                snow(false)
                local okp, errp = pcall(probes, true)
                if not okp then log("the hall's probes: " .. tostring(errp)) end
                local ok, err = pcall(menu_lights, false)
                if not ok then menu_lights(true) log("the menu's lights: " .. tostring(err)) end
                S.state, S.check_t = "ready", now
                log(string.format("the castle's hall is up (%.1f s)", now - S.t0))
            end
        elseif now - S.t0 > LOAD_WAIT then
            return fail("waiting for " .. tostring(S.waiting))
        end
    elseif S.state == "ready" and now - (S.check_t or 0) > 0.5 then
        S.check_t = now
        local f = safe(find, C .. "/st11_Env/" .. ROOM)
        if not (f and f:call("get_Active") == true) then return fail("its room went") end
    end
end
-- REFramework's "Reset scripts": the next copy starts knowing nothing, so everything is put back now
function coop8_lobbyscene_reset()
    if S.state ~= "off" then off("scripts reset") end
    if S.chapters_ours and not starting() then
        local f = safe(find, CHAPTERS)
        if up(f) then pcall(f.call, f, "deactivate") end
    end
    S.close_chapters, S.chapters_ours, S.use_t = false, false, nil
end
pcall(re.on_script_reset, function() if coop8_lobbyscene_gen == GEN then pcall(coop8_lobbyscene_reset) end end)
re.on_frame(function()
    if coop8_lobbyscene_gen ~= GEN then return end
    local ok, err = pcall(frame, os.clock())
    if not ok and os.clock() - (S.err_t or -100) > 10 then S.err_t = os.clock() log("frame error: " .. tostring(err)) end
end)

-- the hall's exposure, each frame it shows with its own light: after the game's tone-map controller (late update),
-- before the frame is drawn
re.on_pre_application_entry("BeginRendering", function()
    if coop8_lobbyscene_gen ~= GEN or S.state ~= "ready" or not S.menu_lights then return end
    local ok, err = pcall(tone)
    if not ok and os.clock() - (S.tone_err_t or -100) > 10 then S.tone_err_t = os.clock() log("tone error: " .. tostring(err)) end
end)

-- the game starts: every request...Jump of the scene changer, before it runs (hooked once; a reload's copy is found
-- through the global)
if not coop8_lobbyscene_hooked then
    coop8_lobbyscene_hooked = true
    local td = sdk.find_type_definition("app.SceneTransitionManager")
    local n = 0
    for _, mt in ipairs(td and td:get_methods() or {}) do
        local name = mt:get_name()
        if name:find("^request") and name:find("Jump") then
            n = n + 1
            sdk.hook(mt, function()
                if coop8_lobbyscene_on_jump then
                    local ok, err = pcall(coop8_lobbyscene_on_jump, name)
                    if not ok then log("jump error: " .. tostring(err)) end
                end
            end, function(r) return r end)
        end
    end
    log(n .. " game starts hooked")
end
log("loaded (generation " .. GEN .. ")")
