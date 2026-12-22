-- t_stage_mode_looks.lua (bot test, 2026-12-22): the lobby's bodies in The Mercenaries, at the main menu.
--   1 Lady Dimitrescu stands as herself (owner: "Lady Ds finger blades are going through her body"): her own idle plays, her claws
--     are drawn in (only her own clips move their joints), her feet on the floor, she is the tallest and her name is on screen;
--   2 Heisenberg has his own height in the mode (owner: "shouldn't Heisenberg be a bit taller for the mercenaries mode");
--     Ethan and he hold the mode's weapons (owner: "posed with their weapons kits"): in the hand, held, clear of each other;
--   3 the same lobby set to the story: Heisenberg as tall as Ethan again (matched for the story's drawers and taps, owner 2026-12-19).
-- Answers "running", then TSL.result.
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
if not sc:call("findGameObject(System.String)", "GUIMainMenu") then return "SKIP: not at the main menu" end
local keep = { owned = coop8_rose_owned, known = coop8_mercs_known_fake, game = coop8_lobby_data.game, fake = coop8_session_fake }
TSL = { phase = 1, t0 = os.clock(), bad = {}, n = 0 }
local rows = {}
for i, k in ipairs({ "ethan", "heisenberg", "dimitrescu" }) do rows[i] = { id = tostring(i), name = "P" .. i, look = k, host = i == 1, me = i == 1, ready = true } end
coop8_rose_owned = function() return true end
coop8_mercs_known_fake = { chars = { true, true, true, true }, stages = { [0] = true } }
coop8_session_fake = { state = "hosting", type = "friends", lobby = "109775241000000001", owner = "1", owner_name = "P1", peer = "2", members = 3, max = 4,
    chapter = "-", error = "-", members_list = rows }
coop8_stage_fake_members = rows
coop8_lobby_data.game = { kind = "merc", stage = 0, lobby = "109775241000000001" }
local function want(what, ok, info) TSL.n = TSL.n + 1 if not ok then TSL.bad[#TSL.bad + 1] = what .. ": " .. tostring(info) end end
local function finish()
    coop8_stage_fake_members, coop8_session_fake, coop8_rose_owned, coop8_mercs_known_fake, coop8_lobby_data.game = nil, keep.fake, keep.owned, keep.known, keep.game
    TSL.result = #TSL.bad == 0 and "TSL PASS " .. TSL.n or "FAIL " .. table.concat(TSL.bad, "; ")
end
local function at(b, joint) local j = b.root:call("get_Transform"):call("getJointByName", joint) return j and j:call("get_Position") end
local function up(b, joint) return at(b, joint).y - b.pos.y end
local function scale(b) return b.root:call("get_Transform"):call("get_LocalScale").y end
local function step()
    local T, now = TSL, os.clock()
    local b = coop8_stage_bodies()
    if now - T.t0 > 30 then want("phase " .. T.phase .. " in 30 s", false, #b) finish() return end
    if #b ~= 3 then return end
    for _, x in ipairs(b) do if not (x.built and x.shown and x.endf > 0) then T.since = nil return end end
    if T.phase == 1 then
        T.since = T.since or now
        if now - T.since < 1.5 then return end
        local d = b[3]
        if not T.f0 then T.f0, T.ft = d.frame, now return end
        if now - T.ft < 0.5 then return end
        local td = coop8_stage_data.bodies[3]
        want("her own idle", td.layer:call("get_MotionBankID") == 21 and d.clip == 0, tostring(td.layer:call("get_MotionBankID")) .. "/" .. tostring(d.clip))
        want("it plays", d.frame ~= T.f0 and d.endf > 800, d.frame .. "/" .. d.endf)
        for _, n in ipairs({ "R_Index", "L_Index", "R_Middle", "L_Middle", "R_Pinky", "L_Pinky" }) do
            local len = (at(d, n .. "Nail") - at(d, n .. "FEnd")):length()
            want("claw drawn in " .. n, len < 0.10, string.format("%.2f m", len))
        end
        local foot = math.min(up(d, "L_Toe"), up(d, "R_Toe"))
        want("her feet on the floor", foot > -0.02 and foot < 0.16, string.format("%.2f", foot))
        want("the tallest", up(d, "Head") > up(b[1], "Head") + 0.4, string.format("%.2f", up(d, "Head")))
        for _, t in ipairs(coop8_stage_tags()) do
            local size = imgui.get_display_size()
            local top = (size.y - math.min(size.x, size.y * 16 / 9) * 9 / 16) / 2
            if t.slot == 3 then T.tag = true want("her name is on screen", t.y > top, string.format("%.0f, picture from %.0f", t.y, top))
                local head = draw.world_to_screen(at(d, "Head")) want("and over her head", t.y < head.y - 15 * size.y / 1080, string.format("%.0f, head %.0f", t.y, head.y)) end
        end
        want("she has a name", T.tag, "none")
        T.hz = up(b[2], "Head")
        for i, who in ipairs({ "Ethan", "Heisenberg" }) do
            local x = b[i]
            want(who .. " has a weapon", x.weapon ~= nil, "none")
            if x.weapon then
                want(who .. " holds it", x.held, x.clip)
                want(who .. "'s is drawn", x.weapon:call("get_DrawSelf") == true and x.weapon_ok, tostring(x.weapon_ok))
                local w, r, l = x.weapon:call("get_Transform"):call("get_Position"), at(x, "R_Wep"), at(x, "L_Wep") or at(x, "L_Hand")
                want(who .. "'s is in the right hand", (w - r):length() < 0.12, string.format("%.2f m", (w - r):length()))
                want(who .. "'s hand is up", r.y - x.pos.y > 0.75, string.format("%.2f", r.y - x.pos.y))
            end
        end
        want("Lady Dimitrescu has her claws, no weapon", d.weapon == nil, "one")
        want("room between them", (b[2].pos - b[1].pos):length() > 1.0, string.format("%.2f", (b[2].pos - b[1].pos):length()))
        want("Heisenberg's own size", math.abs(scale(b[2]) - 1.0) < 0.001, scale(b[2]))
        T.phase, T.t0, T.since = 3, now, nil
        coop8_lobby_data.game = { kind = "story", lobby = "109775241000000001" }
    else
        if math.abs(scale(b[2]) - 0.9667) > 0.001 or b[1].weapon then return end
        T.since = T.since or now
        if now - T.since < 1.0 then return end
        want("in the story as before, and shorter", T.hz - up(b[2], "Head") > 0.03, string.format("%.3f / %.3f", T.hz, up(b[2], "Head")))
        want("no weapons in the story's lobby", b[1].weapon == nil and b[2].weapon == nil, "one")
        finish()
    end
end
if not TSL_hooked then
    TSL_hooked = true
    re.on_frame(function()
        if not TSL or TSL.result then return end
        local ok, err = pcall(TSL_STEP)
        if not ok then TSL.bad[#TSL.bad + 1] = "error: " .. tostring(err) pcall(TSL_FINISH) end
    end)
end
TSL_STEP, TSL_FINISH = step, finish
return "running"
