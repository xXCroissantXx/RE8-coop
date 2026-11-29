-- t_lobby_host.lua (bot test, plan Task 7): the session host's Start lines at the main menu (a hosting session through
-- coop8_session_fake). TLH_STAGE: 1 = the co-op page shows Start: Continue / Load Game / New Game; "Start: New Game"
-- opens the game's difficulty choice; 2 (a second later) = nothing sent; backed out (the game's own onCancelDifficulty);
-- 3 (a second later) = still nothing sent (RF4), then a real start from the menu (StartLoadAuto + requestLoadGameJump,
-- as the game's Continue does) and 4 (a second later) = exactly one lobbystart sent. Prints "TLH <stage> PASS/FAIL".
local stage = TLH_STAGE or 1
local L = coop8_lobby_data
if not (L and coop8_lobby_root_page and coop8_gamemenu_open) then return "TLH " .. stage .. " FAIL: lobby / gamemenu missing" end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "GUIMainMenu")
local m = go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local bad = {}
if stage == 1 then
    if not (m and go:call("get_DrawSelf")) then return "SKIP: not at the main menu" end
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Me",
        peer = "2", members = 2, error = "-" }
    L.sent_start_t = nil
    TLH = { log0 = L.stamp_n }
    local page = coop8_lobby_root_page()
    if not coop8_gamemenu_open("main", page) then bad[#bad + 1] = "page didn't open" end
    local labels = {}
    for _, l in ipairs(page.lines or {}) do labels[#labels + 1] = type(l.label) == "function" and l.label() or l.label end
    local s = table.concat(labels, ", ")
    if not (s:find("Start: Continue", 1, true) and s:find("Start: Load Game", 1, true) and s:find("Start: New Game", 1, true)) then bad[#bad + 1] = "lines: " .. s end
    for _, l in ipairs(page.lines or {}) do if l.label == "Start: New Game" then l.run(os.clock()) end end
elseif stage == 2 then
    if L.sent_start_t then bad[#bad + 1] = "sent on the press" end
    if m then pcall(m.call, m, "onCancelDifficulty") end
elseif stage == 3 then
    if L.sent_start_t then bad[#bad + 1] = "sent after backing out" end
    local H = sdk.find_type_definition("app.SaveLoadHelper")
    pcall(function() H:get_method("StartLoadAuto(System.Object)"):call(nil, nil) end)
    TLH.load_t = os.clock()
    re.on_frame(function()
        if not TLH or TLH.jumped or os.clock() - TLH.load_t < 1.5 then return end
        TLH.jumped = true
        local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
        pcall(stm.call, stm, "requestLoadGameJump", false)
    end)
else
    if not L.sent_start_t then bad[#bad + 1] = "nothing sent on the real start" end
    if (L.stamp_n or 0) - (TLH.log0 or 0) ~= 1 then bad[#bad + 1] = "sent " .. tostring((L.stamp_n or 0) - (TLH.log0 or 0)) .. " times" end
    coop8_session_fake = nil
end
return "TLH " .. stage .. " " .. (#bad == 0 and "PASS" or ("FAIL: " .. table.concat(bad, "; ")))
