-- t_lobby_look.lua (bot test, the co-op lobby plan Task 7): the main menu's look while the co-op lobby shows
-- (coop8_gamemenu.lua): the list moved left, the game's logo hidden, the lobby's header up; off: the game's own look.
-- Bot at the main menu, the game's own list. Checks: on, off, on then the menu hiding (coop8_gamemenu_hidden, what the
-- onHide hook runs), and the frame's own call while a lobby page is the root (a stand-in page titled "Co-op lobby").
-- (The reload's repair is checked by a script: a snippet can't reload one.)
local function at_menu()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and sc:call("findGameObject(System.String)", "GUIMainMenu")
    return go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
end
if not at_menu() then return "SKIP: not at the main menu" end      -- (run_tests.py runs it in play too)
if not (coop8_gamemenu_lobby_look and coop8_gamemenu_look_state) then return "FAIL coop8_gamemenu_lobby_look missing" end
local bad, n = {}, 0
local function want(what, ok, info) n = n + 1 if not ok then bad[#bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local function st() return coop8_gamemenu_look_state() or {} end
coop8_gamemenu_lobby_look(false)
local s0 = st()
want("off at the start: list where the game has it", s0.list_x ~= nil and s0.list_x == s0.list_x_game, tostring(s0.list_x) .. "/" .. tostring(s0.list_x_game))
want("off at the start: logo", s0.logo_visible == true)
coop8_gamemenu_lobby_look(true)
local s1 = st()
want("on: list moved left", s1.list_x and s1.list_x_game and s1.list_x < s1.list_x_game - 100, tostring(s1.list_x) .. "/" .. tostring(s1.list_x_game))
want("on: no logo", s1.logo_visible == false)
want("on: header", s1.header_shown == true)
coop8_gamemenu_lobby_look(true)
want("on twice: the game's place kept", st().list_x_game == s0.list_x_game, st().list_x_game)
coop8_gamemenu_lobby_look(false)
local s2 = st()
want("off: list back", s2.list_x == s0.list_x_game, s2.list_x)
want("off: logo", s2.logo_visible == true)
want("off: no header", s2.header_shown == false)
coop8_gamemenu_lobby_look(true)
if coop8_gamemenu_hidden then coop8_gamemenu_hidden() end
local s3 = st()
want("hidden: off", s3.list_x == s0.list_x_game and s3.logo_visible == true and s3.header_shown == false,
    tostring(s3.list_x) .. " " .. tostring(s3.logo_visible) .. " " .. tostring(s3.header_shown))
-- the frame's own: a lobby page as the root turns it on, its leaving off
want("frame: lobby root", coop8_gamemenu_lobby_root ~= nil)
if coop8_gamemenu_lobby_root then
    -- (only in a session: the owner wants every menu as it was unless a co-op lobby is really up, 2026-12-21)
    local saved = coop8_session_fake
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "1", owner = "1", owner_name = "Me", peer = "-", peer_name = "-", members = 1, error = "-", members_list = {} }
    want("frame: no page, not the lobby", coop8_gamemenu_lobby_root({}) == false)
    want("frame: the lobby page", coop8_gamemenu_lobby_root({ { title = "Co-op lobby" } }) == true)
    want("frame: a page over the lobby", coop8_gamemenu_lobby_root({ { title = "Co-op lobby" }, { title = "Start the game" } }) == true)
    want("frame: the plain Co-op page", coop8_gamemenu_lobby_root({ { title = "Co-op" } }) == false)
    coop8_session_fake.state = "joined"
    want("frame: the lobby page, joined", coop8_gamemenu_lobby_root({ { title = "Co-op lobby" } }) == true)
    coop8_session_fake.state = "none"
    want("frame: the session over under a page: not the lobby", coop8_gamemenu_lobby_root({ { title = "Co-op lobby" }, { title = "Start the game" } }) == false)
    coop8_session_fake.state = "error"
    want("frame: a failed session: not the lobby", coop8_gamemenu_lobby_root({ { title = "Co-op lobby" } }) == false)
    coop8_session_fake = saved
end
coop8_gamemenu_lobby_look(false)
return #bad == 0 and ("TLL PASS " .. n) or ("FAIL " .. table.concat(bad, "; "))
