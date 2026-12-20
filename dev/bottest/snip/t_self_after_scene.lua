-- t_self_after_scene.lua (dev test, a third-person game with a character picked; playtest 2026-12-19: "after most
-- cutscenes ethan model would show back up and overlap with the model"). During a cutscene our player's own Ethan
-- meshes are on (the game's scene shows him); after it they go off again, but only those the game had on at that
-- moment were taken: one the game switched on a moment later stayed on, under our character. Acted out here: a fake
-- cutscene, two Ethan meshes held off by "the game" as it ends, then switched on 0.5 s later. Within 1.5 s every one of
-- our player's third-person Ethan meshes must be off again - read as the frame is drawn (before PrepareRendering): bot
-- A 2026-12-19, the game switched Ethan's hair and face on in every frame before drawing it, and the mod switched them
-- off only after (on_frame: off in 120 of 120 frames; at PrepareRendering: on in 120 of 120). ShadowHead (the face for
-- the shadow only, same mesh file as the face) is the game's and stays on.
--   running ...  ->  TSA.result
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_self_state and coop8_cutscene_running) then return "FAIL: no self functions" end
local st = coop8_ghost_self_state()
if not st.key or not st.shown then return "SKIP: our character isn't shown in third person (key " .. tostring(st.key) .. ")" end
local function ethan_meshes()
    local list = {}
    local function walk(tr, d)
        if d > 3 then return end
        local go = tr:call("get_GameObject")
        local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        local p = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
        if p and p:find("_GE/Character/Ch/ch01/1200/", 1, true) and safe(go.call, go, "get_Name") ~= "ShadowHead" then
            list[#list + 1] = m
        end
        local ch = safe(tr.call, tr, "get_Child")
        while ch do walk(ch, d + 1) ch = safe(ch.call, ch, "get_Next") end
    end
    walk(B.player():call("get_Transform"), 0)
    return list
end
local all = ethan_meshes()
if #all < 3 then return "SKIP: fewer than 3 third-person Ethan meshes (" .. #all .. ")" end
TSA = { result = nil }
local real_running = coop8_cutscene_running
local t0 = os.clock()
local held = { all[1], all[2] }
local step = 0
local gen = {}
TSA.gen = gen
re.on_frame(function()
    if TSA.gen ~= gen or TSA.result then return end
    local ok, err = pcall(function()
        local now = os.clock() - t0
        if step == 0 then
            coop8_cutscene_running = function() return true end      -- a cutscene: our Ethan shows
            step = 1
        elseif step == 1 and now > 0.6 then
            for _, m in ipairs(held) do m:call("set_Enabled", false) end   -- the game has these two off as it ends
            coop8_cutscene_running = real_running
            step = 2
        elseif step == 2 and now > 1.1 then
            for _, m in ipairs(held) do m:call("set_Enabled", true) end    -- ...and puts them on a moment later
            step = 3
        elseif step == 3 and now > 2.7 then
            TSA.frames, TSA.drawn_on, TSA.meshes = 0, 0, ethan_meshes()
            step = 4
        elseif step == 4 and TSA.frames >= 30 then
            local s2 = coop8_ghost_self_state()
            if TSA.drawn_on > 0 then TSA.result = "FAIL our Ethan meshes drawn " .. TSA.drawn_on .. " times in 30 frames (as drawn, after the scene)"
            elseif not s2.shown then TSA.result = "FAIL our character not shown again after the scene"
            else TSA.result = "PASS every Ethan mesh off as drawn (" .. #all .. " meshes, 30 frames), our character shown" end
        end
    end)
    if not ok then coop8_cutscene_running = real_running; TSA.result = "FAIL error " .. tostring(err) end
end)
re.on_pre_application_entry("PrepareRendering", function()
    if TSA.gen ~= gen or not TSA.meshes or TSA.result then return end
    pcall(function()
        TSA.frames = TSA.frames + 1
        for _, m in ipairs(TSA.meshes) do if m:call("get_Enabled") then TSA.drawn_on = TSA.drawn_on + 1 end end
    end)
end)
return "running ..."
