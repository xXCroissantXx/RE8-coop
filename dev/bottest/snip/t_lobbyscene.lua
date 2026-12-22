-- t_lobbyscene.lua (bot test): the lobby's scene is the castle's main hall (coop8_lobbyscene.lua), loaded at the main
-- menu while the lobby is up and gone again after (owner 2026-12-21: flat ground, the castle's main room). Bot at the
-- main menu, through coop8_stage_fake_members. Answers "running", then TLS.result. Phases:
--   up       four members: the hall is ready within 8 s (its two rooms active, its lights drawn, the menu's snow
--            hidden), everyone stands on its floor at ONE height (the floor is flat: that was the point), on the
--            ground the ray finds, on screen; the camera is in the hall; the hall is lit as in the game: the menu's
--            own outdoor lights aren't drawn and the renderer gets the castle's exposure (owner 2026-12-21: "the
--            lighting for the castle still looks a little too light": it had the menu's lights on top of its own);
--   off      nobody: the chapter's folder is off again at once, "Chapter" as it was, the snow drawn, nothing left,
--            the menu's lights drawn and the game's own exposure back;
--   blocked  the hall can't load (coop8_lobbyscene_block): the scene by the menu's path instead, on its ground;
--   jump     the game starts (coop8_lobbyscene_on_jump): the hall is gone in that call and stays gone;
--   stress   30 times on and off at changing intervals, cut short while loading too: off at the end, nothing left.
local function scene() return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") end
local function at_menu()
    local go = scene():call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not at_menu() then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
if not coop8_lobbyscene_state then return "FAIL coop8_lobbyscene missing" end
local function folder(path)
    local f = scene():call("get_FirstFolder")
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
local function active(path) local f = folder(path) return f ~= nil and (f:call("get_Active") == true or f:call("get_Activating") == true) end
local function snow_drawn()
    local go = scene():call("findGameObject(System.String)", "effect_snow")
    if not go then return nil end
    return go:call("get_DrawSelf") == true
end
-- the menu's own lights and light probes: under the active MainMenu_<time>/Light/<x>/, "Area01_Common..." and
-- "MainMenu_probe..." (Morning on the bots)
local function menu_lights()
    local out = {}
    local m = folder("MainMenu")
    local k = m and m:call("get_Child")
    while k do
        if k:call("get_Name") ~= "MainMenuEnv" and k:call("get_Active") == true then
            local l = k:call("get_Child")
            while l and l:call("get_Name") ~= "Light" do l = l:call("get_Next") end
            local a = l and l:call("get_Child")
            while a do
                local b = a:call("get_Child")
                while b do
                    local n = b:call("get_Name")
                    if n:find("^Area01_Common") or n:find("^MainMenu_probe") then out[#out + 1] = b end
                    b = b:call("get_Next")
                end
                a = a:call("get_Next")
            end
        end
        k = k:call("get_Next")
    end
    return out
end
local function menu_lights_drawn()
    local n, all = 0, menu_lights()
    for _, f in ipairs(all) do if f:call("get_Draw") == true then n = n + 1 end end
    return n, #all
end
-- What the renderer gets: the camera's tone mapping read right after BeginRendering ran (the mod writes just before
-- it; the game's controller writes its own values every late update, so a read from re.on_frame may see either).
if not TLS_tone_hooked then
    TLS_tone_hooked = true
    re.on_application_entry("BeginRendering", function()
        if not TLS or TLS.result then return end
        pcall(function()
            local tm = sdk.get_primary_camera():call("get_GameObject"):call("getComponent(System.Type)", sdk.typeof("via.render.ToneMapping"))
            TLS.tone = { ev = tm:call("get_EV"), lo = tm:call("get_MinWhitePoint"), hi = tm:call("get_MaxWhitePoint") }
        end)
    end)
end
local function tone_is(t, ev, lo, hi)
    return t ~= nil and math.abs(t.ev - ev) < 0.01 and math.abs(t.lo - lo) < 0.01 and math.abs(t.hi - hi) < 0.01
end
local function tone_text(t) return t and string.format("EV %.2f white %.1f-%.1f", t.ev, t.lo, t.hi) or "-" end
local function count() return #coop8_elements(scene():call("findComponents(System.Type)", sdk.typeof("via.Transform"))) end
local C = "Chapter/Chapter2_2"
local ROOMS = { C .. "/st11_Env/st11_016_MainHall_In2F", C .. "/st11_Env/st11_017_MainHall_Pr2F" }
local LIGHT = C .. "/Chapter2_2_Light/Area02_time/Area02_morning/st11_017_MainHall_Pr2F"
local PROBES = C .. "/Chapter2_2_Light/Area02_time/Area02_morning/Area02_Probe_morning/st11_016_MainHall_In2F"
local FLOOR = -8.70
-- the strength of the hall's own light probes: what lights the characters there (nil: not in the scene)
local function hall_probes()
    for _, c in ipairs(coop8_elements(scene():call("findComponents(System.Type)", sdk.typeof("via.render.LightProbes")))) do
        local f = c:call("get_GameObject"):call("get_Folder")
        if f and f:call("get_Path") == PROBES then return c:call("get_Intensity") end
    end
    return nil
end
local function rows(...)
    local t = {}
    for i, k in ipairs({ ... }) do t[i] = { id = tostring(i), name = "P" .. i, look = k, host = i == 1, ready = false } end
    return t
end
if coop8_lobbyscene_state().state ~= "off" or active(C) then return "FAIL: the hall is loaded before the test" end
if snow_drawn() ~= true then return "FAIL: the menu's snow isn't drawn before the test (" .. tostring(snow_drawn()) .. ")" end
do
    local n, all = menu_lights_drawn()
    if all < 2 or n ~= all then return "FAIL: the menu's own lights aren't all drawn before the test (" .. n .. " of " .. all .. ")" end
end
TLS = { phase = "up", t0 = os.clock(), bad = {}, n = 0, n0 = count(), chapter0 = active("Chapter") }
coop8_lobbyscene_block = nil
coop8_stage_fake_members = rows("ethan", "heisenberg", "rose", "chris_gear")
local function want(what, ok, info) TLS.n = TLS.n + 1 if not ok then TLS.bad[#TLS.bad + 1] = what .. (info and (": " .. tostring(info)) or "") end end
local function all_ready(n)
    local b = coop8_stage_bodies()
    if #b ~= n then return false end
    for _, x in ipairs(b) do if not (x.built and x.endf > 0 and x.shown) then return false end end
    return true
end
local function on_screen(b)
    local s = draw.world_to_screen(Vector3f.new(b.pos.x, b.pos.y + 1.0, b.pos.z))
    local w = imgui.get_display_size()
    return s ~= nil and s.x > w.x * 0.30 and s.x < w.x and s.y > 0 and s.y < w.y, s and string.format("%.0f,%.0f", s.x, s.y) or "-"
end
local function gone(tag)
    local st = coop8_lobbyscene_state()
    want(tag .. ": the scene is off", st.state == "off", st.state)
    want(tag .. ": the chapter's folder is off", not active(C))
    want(tag .. ": \"Chapter\" as it was", active("Chapter") == TLS.chapter0, tostring(active("Chapter")))
    want(tag .. ": the menu's snow is drawn", snow_drawn() == true, tostring(snow_drawn()))
    want(tag .. ": nothing left in the scene", count() <= TLS.n0 + 5, count() .. " / " .. TLS.n0)
    local n, all = menu_lights_drawn()
    want(tag .. ": the menu's lights are drawn", n == all and all >= 2, n .. " of " .. all)
    local t0 = TLS.tone0
    want(tag .. ": the game's own exposure", t0 ~= nil and tone_is(TLS.tone, t0.ev, t0.lo, t0.hi), tone_text(TLS.tone) .. " / " .. tone_text(t0))
end
local function finish()
    coop8_stage_fake_members, coop8_lobbyscene_block = nil, nil
    TLS.result = #TLS.bad == 0 and ("TLS PASS " .. TLS.n) or ("FAIL " .. table.concat(TLS.bad, "; "))
end
local GAPS = { 0.05, 0.3, 0.8, 1.6, 0.1, 0.5 }
local function step()
    local now = os.clock()
    local T = TLS
    local st = coop8_lobbyscene_state()
    if T.phase == "up" then
        if not T.tone0 and T.tone and st.state ~= "ready" then T.tone0 = T.tone end        -- (the menu's, while it loads)
        if st.state == "ready" and not T.ready_t then T.ready_t = now - T.t0 end
        if st.state == "ready" and now - T.t0 - T.ready_t < 0.3 then return end            -- (a few frames drawn)
        if st.state == "ready" and all_ready(4) then
            want("up: ready within 8 s", T.ready_t <= 8, string.format("%.1f", T.ready_t))
            for _, p in ipairs(ROOMS) do want("up: active " .. p:match("[^/]+$"), active(p)) end
            local lf = folder(LIGHT)
            want("up: the hall's lights drawn", lf ~= nil and lf:call("get_Draw") == true)
            local pf = folder(PROBES)
            want("up: the hall's light probes drawn", pf ~= nil and pf:call("get_Draw") == true)
            want("up: the menu's snow hidden", snow_drawn() == false, tostring(snow_drawn()))
            local n, all = menu_lights_drawn()
            want("up: the menu's own lights aren't drawn", n == 0 and all >= 2, n .. " of " .. all)
            -- (owner 2026-12-21, of the warm hall: "rose looks a little over exposed the front lighting should maybe be a
            -- bit softer": the characters' light there is the hall's light probes, at 1.0)
            local hp = hall_probes()
            want("up: the light on the characters is softened", hp ~= nil and math.abs(hp - 0.75) < 0.01, tostring(hp))
            want("up: the menu's exposure was read", T.tone0 ~= nil)
            want("up: the renderer gets the castle's exposure", tone_is(T.tone, 0.8, 2.0, 5.0), tone_text(T.tone) .. " (the menu's: " .. tone_text(T.tone0) .. ")")
            local b = coop8_stage_bodies()
            for i, x in ipairs(b) do
                want("up: on the floor " .. i, math.abs(x.pos.y - FLOOR) <= 0.03, string.format("%.3f", x.pos.y))
                want("up: one height " .. i, math.abs(x.pos.y - b[1].pos.y) <= 0.01, string.format("%.3f / %.3f", x.pos.y, b[1].pos.y))
                local g = coop8_stage_ground(x.pos.x, x.pos.z, x.pos.y)
                want("up: the ray finds the floor " .. i, g ~= nil and math.abs(g - x.pos.y) <= 0.03, tostring(g))
                local ok, at = on_screen(x)
                want("up: on screen " .. i, ok, at)
            end
            local cam = sdk.get_primary_camera()
            local p = cam:call("get_GameObject"):call("get_Transform"):call("get_Position")
            want("up: the camera is in the hall", p.x > -70 and p.x < -48 and p.z > -37 and p.z < -20 and p.y > -9 and p.y < 0, string.format("%.1f,%.1f,%.1f", p.x, p.y, p.z))
            T.phase, T.t0 = "off", now
            coop8_stage_fake_members = {}
        elseif now - T.t0 > 40 then want("up: the hall and four bodies in 40 s", false, st.state .. " " .. #coop8_stage_bodies()) finish() end
    elseif T.phase == "off" then
        if now - T.t0 < 1.0 then return end
        gone("off")
        T.phase, T.t0 = "blocked", now
        coop8_lobbyscene_block = true
        coop8_stage_fake_members = rows("ethan", "heisenberg")
    elseif T.phase == "blocked" then
        if all_ready(2) and st.state == "failed" then
            want("blocked: no chapter folder", not active(C))
            for i, x in ipairs(coop8_stage_bodies()) do
                local g = coop8_stage_ground(x.pos.x, x.pos.z, x.pos.y)
                want("blocked: by the menu's path, on its ground " .. i, x.pos.y < -30 and g ~= nil and math.abs(x.pos.y - g) <= 0.06, string.format("%.2f / %s", x.pos.y, tostring(g)))
            end
            want("blocked: the menu's snow still falls", snow_drawn() == true)
            local n, all = menu_lights_drawn()
            want("blocked: the menu's lights stay", n == all and all >= 2, n .. " of " .. all)
            want("blocked: the menu's exposure stays", T.tone0 ~= nil and tone_is(T.tone, T.tone0.ev, T.tone0.lo, T.tone0.hi), tone_text(T.tone))
            coop8_stage_fake_members, coop8_lobbyscene_block = {}, nil
            T.phase, T.t0 = "jump0", now
        elseif now - T.t0 > 30 then want("blocked: the other scene in 30 s", false, st.state .. " " .. #coop8_stage_bodies()) finish() end
    elseif T.phase == "jump0" then
        if now - T.t0 < 1.0 then return end
        want("blocked, then nobody: off", st.state == "off", st.state)
        coop8_stage_fake_members = rows("ethan", "heisenberg")
        T.phase, T.t0 = "jump", now
    elseif T.phase == "jump" then
        if st.state == "ready" then
            local hp = hall_probes()
            want("jump: a second time up, softened once (not twice)", hp ~= nil and math.abs(hp - 0.75) < 0.01, tostring(hp))
            coop8_lobbyscene_on_jump("test")
            want("jump: off in that call", coop8_lobbyscene_state().state == "off", coop8_lobbyscene_state().state)
            want("jump: the snow is drawn in that call", snow_drawn() == true)
            local n, all = menu_lights_drawn()
            want("jump: the menu's lights are drawn in that call", n == all and all >= 2, n .. " of " .. all)
            T.phase, T.t0 = "jump2", now
        elseif now - T.t0 > 20 then want("jump: ready in 20 s", false, st.state) finish() end
    elseif T.phase == "jump2" then
        if now - T.t0 < 1.5 then return end
        want("jump: stays off though the lobby is still up", st.state == "off" and not active(C), st.state)
        want("jump: not counted as loading", coop8_lobbyscene_busy() == false)
        coop8_stage_fake_members = {}
        T.phase, T.t0, T.i, T.next = "stress", now, 0, now + 6.0        -- (past the hold a jump leaves)
    elseif T.phase == "stress" then
        if now < T.next then return end
        T.i = T.i + 1
        if T.i > 60 then
            coop8_stage_fake_members = {}
            T.phase, T.t0 = "end", now
            return
        end
        coop8_stage_fake_members = T.i % 2 == 1 and rows("ethan", "heisenberg") or {}
        T.next = now + GAPS[(T.i // 2) % #GAPS + 1]
    elseif T.phase == "end" then
        if now - T.t0 < 1.5 then return end
        gone("stress")
        finish()
    end
end
TLS_step = step               -- (the hook is made once per game; a later run's step through the global)
if not TLS_hooked2 then
    TLS_hooked2 = true
    re.on_frame(function()
        if not TLS or TLS.result then return end
        local ok, err = pcall(TLS_step)
        if not ok then TLS.bad[#TLS.bad + 1] = "error: " .. tostring(err) pcall(finish) end
    end)
end
return "running"
