-- t_stage_bodies.lua (bot test, the co-op lobby plan Task 5): the lobby's bodies in the menu's field (coop8_stage.lua),
-- through coop8_stage_fake_members. Bot at the main menu. Answers "running", then TSB.result. Phases:
--   1 two (Ethan, Heisenberg): built, the stand clip playing (EndFrame > 0, its frame moving), joints, shown, apart,
--     on screen right of a third of its width;
--   2 four (+ Rose, Chris in tactical gear): all four built, playing and on screen;
--   3 a key this version doesn't know: that body is Ethan;
--   4 a member changes character: their body is built again as the new one;
--   5 nobody: no body left, nothing named coop8_stage_* in the scene.
local function at_menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not at_menu() then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
if not coop8_stage_bodies then return "FAIL coop8_stage_bodies missing" end
local function rows(...)
    local t = {}
    for i, k in ipairs({ ... }) do t[i] = { id = tostring(i), name = "P" .. i, look = k, host = i == 1, ready = false } end
    return t
end
TSB = { phase = 1, t0 = os.clock(), bad = {}, n = 0 }
coop8_stage_fake_members = rows("ethan", "heisenberg")
local function want(what, ok, info) TSB.n = TSB.n + 1 if not ok then TSB.bad[#TSB.bad + 1] = what .. (info and (": " .. tostring(info)) or "") end end
local function all_ready(n, keys)
    local b = coop8_stage_bodies()
    if #b ~= n then return false end
    for i, x in ipairs(b) do
        if not (x.built and x.endf > 0 and x.shown) then return false end
        if keys and keys[i] and x.look ~= keys[i] then return false end
    end
    return true
end
local function on_screen(b)
    local s = draw.world_to_screen(Vector3f.new(b.pos.x, b.pos.y + 1.0, b.pos.z))
    local w = imgui.get_display_size()
    return s ~= nil and s.x > w.x * 0.33 and s.x < w.x and s.y > 0 and s.y < w.y, s and string.format("%.0f,%.0f", s.x, s.y) or "-"
end
local function joints(b)
    local js = b.root and b.root:call("get_Transform"):call("get_Joints")
    return js and #coop8_elements(js) or 0
end
local function finish()
    coop8_stage_fake_members = nil
    TSB.result = #TSB.bad == 0 and ("TSB PASS " .. TSB.n) or ("FAIL " .. table.concat(TSB.bad, "; "))
end
local function step()
    local now = os.clock()
    local T = TSB
    if T.phase == 1 then
        if all_ready(2, { "ethan", "heisenberg" }) then
            local b = coop8_stage_bodies()
            if not T.f0 then T.f0, T.ft = b[1].frame, now return end
            if now - T.ft < 0.5 then return end
            want("phase 1: the clip moves", coop8_stage_bodies()[1].frame ~= T.f0, T.f0)
            for i, x in ipairs(b) do
                want("phase 1: joints " .. i, joints(x) > 0, joints(x))
                local ok, at = on_screen(x)
                want("phase 1: on screen " .. i, ok, at)
            end
            local d = (b[1].pos - b[2].pos):length()
            want("phase 1: apart", d >= 0.6, d)
            -- each on the ground under it (the path slopes sideways: one height for both sank Ethan's foot, owner 2026-12-21)
            for i, x in ipairs(coop8_stage_bodies()) do
                local g = coop8_stage_ground and coop8_stage_ground(x.pos.x, x.pos.z, x.pos.y)
                want("phase 1: on the ground " .. i, g ~= nil and math.abs(x.pos.y - g) <= 0.06, g and string.format("%.2f / ground %.2f", x.pos.y, g) or "no ground found")
            end
            T.phase, T.t0 = 2, now
            coop8_stage_fake_members = rows("ethan", "heisenberg", "rose", "chris_gear")
        elseif now - T.t0 > 20 then want("phase 1: two bodies in 20 s", false, #coop8_stage_bodies()) finish() end
    elseif T.phase == 2 then
        if all_ready(4) then
            for i, x in ipairs(coop8_stage_bodies()) do local ok, at = on_screen(x) want("phase 2: on screen " .. i, ok, at) end
            T.phase, T.t0 = 3, now
            coop8_stage_fake_members = rows("ethan", "unknown_key")
        elseif now - T.t0 > 30 then want("phase 2: four bodies in 30 s", false, #coop8_stage_bodies()) finish() end
    elseif T.phase == 3 then
        if all_ready(2, { "ethan", "ethan" }) then
            T.phase, T.t0 = 4, now
            coop8_stage_fake_members = rows("ethan", "rose")
        elseif now - T.t0 > 15 then want("phase 3: an unknown key stands as Ethan", false, (coop8_stage_bodies()[2] or {}).look) finish() end
    elseif T.phase == 4 then
        if all_ready(2, { "ethan", "rose" }) then
            T.phase, T.t0 = 5, now
            coop8_stage_fake_members = {}
        elseif now - T.t0 > 15 then want("phase 4: built again as Rose", false, (coop8_stage_bodies()[2] or {}).look) finish() end
    elseif T.phase == 5 then
        if now - T.t0 < 1.0 then return end
        want("phase 5: no bodies", #coop8_stage_bodies() == 0, #coop8_stage_bodies())
        local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        want("phase 5: nothing left in the scene", sc:call("findGameObject(System.String)", "coop8_stage_1") == nil)
        finish()
    end
end
if not TSB_hooked then
    TSB_hooked = true
    re.on_frame(function()
        if not TSB or TSB.result then return end
        local ok, err = pcall(step)
        if not ok then TSB.bad[#TSB.bad + 1] = "error: " .. tostring(err) pcall(finish) end
    end)
end
return "running"
