-- t_stage_idle.lua (bot test, 2026-12-21): the lobby's characters do more than stand (owner: "is there any idle
-- animation you can add to the characters to make them feel more alive", then, of the clips tried on bot B: "The
-- shiver animation and looking at hand animations look like good ones to play randomly"). coop8_stage.lua: between
-- its stand loop a body now and then plays a short gesture its own clips have (Ethan's: the shiver 9080, the look at
-- the hands 1010; Rose's: 1010; Chris's: the shift of weight 8670), then stands again; one body at a time; the stand
-- loops out of step. Checked as PLAYING (EndFrame > 0, the frame moving), not by clip id alone.
-- Bot at the main menu, through coop8_stage_fake_members. Answers "running", then TSI.result. Phases:
--   1 four bodies standing: each has gestures, their stand loops out of step, nobody gesturing unasked yet;
--   2 Ethan asked for 1010: it plays, the others stand;  3 it ends by itself: the stand loop again, playing;
--   4 Chris asked for 8670, and for a clip he hasn't (refused);  5 it ends;
--   6 everyone built again with short waits: by themselves, two or more of them gesture within 32 s, never two at once;
--   7 nobody: no bodies.
local function at_menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not at_menu() then return "SKIP: not at the main menu" end
if not coop8_stage_bodies then return "FAIL coop8_stage_bodies missing" end
if not coop8_stage_gesture then return "FAIL coop8_stage_gesture missing" end
local STAND, LOOK_HANDS, SHIVER, SHIFT = 10, 1010, 9080, 8670
local function rows(...)
    local t = {}
    for i, k in ipairs({ ... }) do t[i] = { id = tostring(i), name = "P" .. i, look = k, host = i == 1, ready = false } end
    return t
end
TSI = { phase = 1, t0 = os.clock(), bad = {}, n = 0 }
coop8_stage_idle_every = { min = 600, max = 601 }            -- (phases 1-5: nobody by themselves)
coop8_stage_fake_members = rows("ethan", "heisenberg", "rose", "chris_gear")
local function want(what, ok, info) TSI.n = TSI.n + 1 if not ok then TSI.bad[#TSI.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local function standing(n)
    local b = coop8_stage_bodies()
    if #b ~= n then return false end
    for _, x in ipairs(b) do if not (x.built and x.shown and x.state == "stand" and x.endf > 0) then return false end end
    return true
end
local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end
local function finish()
    coop8_stage_fake_members = nil
    coop8_stage_idle_every = nil
    TSI.result = #TSI.bad == 0 and ("TSI PASS " .. TSI.n) or ("FAIL " .. table.concat(TSI.bad, "; "))
end
local function show(x) return string.format("%s clip %s frame %.0f/%.0f", tostring(x.state), tostring(x.clip), x.frame or -1, x.endf or -1) end
local function step()
    local now = os.clock()
    local T = TSI
    local b = coop8_stage_bodies()
    if T.phase == 1 then
        if standing(4) then
            if not T.settle then T.settle = now return end
            if now - T.settle < 0.5 then return end
            want("1: Ethan has the shiver and the look at his hands", has(b[1].gestures, SHIVER) and has(b[1].gestures, LOOK_HANDS), table.concat(b[1].gestures or {}, ","))
            want("1: Ethan keeps to those two (the shift of weight is for who has neither)", not has(b[1].gestures, SHIFT), table.concat(b[1].gestures or {}, ","))
            want("1: Heisenberg (Ethan's clips) too", has(b[2].gestures, SHIVER) and has(b[2].gestures, LOOK_HANDS), table.concat(b[2].gestures or {}, ","))
            want("1: Rose has the look at her hands, not Ethan's shiver", has(b[3].gestures, LOOK_HANDS) and not has(b[3].gestures, SHIVER), table.concat(b[3].gestures or {}, ","))
            want("1: Chris has the shift of weight", has(b[4].gestures, SHIFT) and not has(b[4].gestures, SHIVER), table.concat(b[4].gestures or {}, ","))
            for i = 1, 4 do
                want("1: standing " .. i, b[i].clip == STAND, show(b[i]))
                for j = i + 1, 4 do
                    local d = math.abs(b[i].frame - b[j].frame) % b[i].endf
                    d = math.min(d, b[i].endf - d)
                    want("1: stand loops " .. i .. " and " .. j .. " out of step", d >= 20, string.format("%.0f and %.0f", b[i].frame, b[j].frame))
                end
            end
            want("2: Ethan asked for the look at his hands", coop8_stage_gesture(1, LOOK_HANDS) == true)
            T.phase, T.t0 = 2, now
        elseif now - T.t0 > 40 then want("1: four bodies standing in 40 s", false, #b) finish() end
    elseif T.phase == 2 then
        if now - T.t0 < 0.7 then return end
        if not T.f then
            want("2: it plays", b[1].state == "gesture" and b[1].clip == LOOK_HANDS and b[1].endf > 0 and b[1].frame > 0, show(b[1]))
            for i = 2, 4 do want("2: the others stand " .. i, b[i].state == "stand" and b[i].clip == STAND, show(b[i])) end
            T.f, T.ft = b[1].frame, now
            return
        end
        if now - T.ft < 0.4 then return end
        want("2: its frame moves", b[1].clip == LOOK_HANDS and b[1].frame > T.f, string.format("%.1f then %.1f", T.f, b[1].frame))
        T.phase, T.f = 3, nil
    elseif T.phase == 3 then
        if b[1].state == "stand" and b[1].clip == STAND then
            if not T.f then
                want("3: played through (not cut short)", now - T.t0 >= 2.5, string.format("%.1f s", now - T.t0))
                T.f, T.ft = b[1].frame, now
                return
            end
            if now - T.ft < 0.5 then return end
            want("3: the stand loop plays again", b[1].endf > 0 and b[1].frame ~= T.f, show(b[1]))
            want("4: Chris hasn't Ethan's shiver: refused", coop8_stage_gesture(4, SHIVER) == false)
            want("4: Chris asked for the shift of weight", coop8_stage_gesture(4, SHIFT) == true)
            T.phase, T.t0, T.f = 4, now, nil
        elseif now - T.t0 > 12 then want("3: back to standing in 12 s", false, show(b[1])) finish() end
    elseif T.phase == 4 then
        if now - T.t0 < 0.7 then return end
        want("4: it plays", b[4].state == "gesture" and b[4].clip == SHIFT and b[4].endf > 0 and b[4].frame > 0, show(b[4]))
        want("4: a second one asked meanwhile is refused (one at a time)", coop8_stage_gesture(1, LOOK_HANDS) == false)
        T.phase = 5
    elseif T.phase == 5 then
        if b[4].state == "stand" and b[4].clip == STAND then
            coop8_stage_fake_members = {}
            T.phase, T.t0 = 6, now
        elseif now - T.t0 > 10 then want("5: Chris back to standing in 10 s", false, show(b[4])) finish() end
    elseif T.phase == 6 then
        if not T.again then
            if #b > 0 or now - T.t0 < 1.0 then
                if now - T.t0 > 10 then want("6: bodies gone", false, #b) finish() end
                return
            end
            coop8_stage_idle_every = { min = 0.5, max = 1.5 }
            coop8_stage_fake_members = rows("ethan", "heisenberg", "rose", "chris_gear")
            T.again, T.t0, T.who, T.most = true, now, {}, 0
            return
        end
        if not T.up then
            if #b == 4 and b[1].shown and b[2].shown and b[3].shown and b[4].shown then T.up = now
            elseif now - T.t0 > 40 then want("6: four bodies again in 40 s", false, #b) finish() end
            return
        end
        local at_once = 0
        for i, x in ipairs(b) do
            if x.state == "gesture" then
                at_once = at_once + 1
                T.who[i] = true
                if x.clip ~= STAND and x.endf <= 0 and now - (x.gesture_t or now) > 0.5 then T.unbound = show(x) end
            end
        end
        T.most = math.max(T.most, at_once)
        if now - T.up >= 32 then
            local n = 0
            for _ in pairs(T.who) do n = n + 1 end
            want("6: by themselves, two or more of them gestured", n >= 2, n)
            want("6: never two at once", T.most <= 1, T.most)
            want("6: every gesture bound", T.unbound == nil, T.unbound)
            coop8_stage_fake_members = {}
            T.phase, T.t0 = 7, now
        end
    elseif T.phase == 7 then
        if now - T.t0 < 1.0 then return end
        want("7: no bodies", #coop8_stage_bodies() == 0, #coop8_stage_bodies())
        finish()
    end
end
TSI_step = step
if not TSI_hooked then
    TSI_hooked = true
    re.on_frame(function()
        if not TSI or TSI.result then return end
        local ok, err = pcall(TSI_step)
        if not ok then TSI.bad[#TSI.bad + 1] = "error: " .. tostring(err) pcall(finish) end
    end)
end
return "running"
