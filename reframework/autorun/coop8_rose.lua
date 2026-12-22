-- coop8_rose.lua: village-coop, Shadows of Rose (the story of Winters' Expansion) started together from the co-op lobby
-- (2026-12-22, owner: "4 player and dlc", both modes).
--
-- The host opens the expansion's own menu - from the lobby (What to play: Shadows of Rose) or the game's own way - and starts
-- there: New Game, Continue or Load Game. The jump the game then asks for (coop8_lobby.lua hooks it) is sent as
--   lobbystart rose <field> <stamp> <anyway>        field: "n<difficulty>" a new game, "-" a save
-- A guest follows from the main menu: its game opens the same menu (nothing can be started before it), and there
--   * a new game: the host's difficulty, then the game's own new-game jump;
--   * a save: the host's world (coop8_hostworld.lua, the way of a guest without a save), whatever saves the guest has.
-- Only the game's own answer (app.DLCManager) says whether the expansion is there: a guest without it stays at the menu.
-- Saves: coop8_coopsave.lua (41 is her autosave, never written in a co-op world; a typewriter save in an empty slot is).
-- RE8 facts (bots, 2026-12-22): Chapter10Boot opens the menu; requestNewGameJumpCh10("Chapter10_0", true) starts the story;
-- requestLoadGameJumpCh10(false) loads with no save read, for the mod to fill; third person only.

local GEN = (coop8_rose_gen or 0) + 1
coop8_rose_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_rose] " .. tostring(msg)) end end
local function say(text) if coop8_join_say then coop8_join_say(text, true) end log(text) end

local BOOT, FIRST_CHAPTER = "DLCRoot_GE/DLC05/DLC05_2/Chapter10Boot", "Chapter10_0"
local MENU_SETTLE = 1.5            -- s her menu has to be there before a start by script (as at the main menu)
local MENU_FOR, STUCK = 90, 20     -- s her menu may take to come / a start that never left it

coop8_rose = coop8_rose or {}
local R = coop8_rose               -- R.go: the start we follow { phase = "open" | "world" | "load", host, params, t, menu_t }

-- Pure parts ------------------------------------------------------------------------------------------------------
local function difficulty(d)
    d = math.tointeger(tonumber(d))
    return d and d > 0 and d <= 0xffffffff and d or nil
end
function coop8_rose_field(new, diff) return new and "n" .. (difficulty(diff) or 0) or "-" end
function coop8_rose_params(field)
    local d = tostring(field or ""):match("^n(%d+)$")
    return { rose = true, new = d ~= nil, diff = difficulty(d) }
end
-- c: at ("main", "rose": which menu we're at, nil: neither), owned, new, own (F9's Joining: our own save)
function coop8_rose_way(c)
    if not c.owned then return "not owned" end
    if c.at == "main" then return "open" end
    if c.at ~= "rose" then return "wait" end
    if c.new then return "new" end
    return c.own and "own" or "world"
end
-- the session's chapter, as its host's lobby writes it (coop8_chapter_label)
function coop8_rose_playing(chapter) return tostring(chapter):find("^Shadows of Rose") ~= nil end

-- Arrived at the main menu straight from her story (the mod's own jump there: quitting, the game goes by the expansion's menu): her
-- chapter folder was still set, and Continue played the main story's save as hers, in an empty room (bots 2026-12-22).
function coop8_rose_left()
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if not stm or not tostring(stm:get_field("CurrentChapterFolderPath")):find("DLC05_2/", 1, true) then return end
    if stm:call("get_CurrentView") ~= "MainMenu" or stm:call("get_isRunningTransition") == true then return end
    stm:call("requestStoryModeChapterRootFolder")
    log("back at the main menu from Shadows of Rose: the main story's chapters again")
end

-- The game's side --------------------------------------------------------------------------------------------------
function coop8_rose_owned()
    return safe(function()
        return sdk.get_managed_singleton("app.DLCManager"):call("isActive", sdk.find_type_definition("app.DLC"):get_field("DLC05Hash"):get_data(nil))
    end) == true
end
local function jump(name, ...)
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return stm ~= nil and pcall(stm.call, stm, name, ...) == true
end
function coop8_rose_open_menu() return jump("requestBonusContentJump", BOOT) end
function coop8_rose_difficulty()
    local grm = sdk.get_managed_singleton("app.Ch10GameRecordManager")
    return grm and safe(grm.call, grm, "getDifficulty", false) or nil
end

-- Following the host ------------------------------------------------------------------------------------------------
local function done(why)
    if why then log(why) end
    R.go = nil
    if coop8_lobby_guest_phase then coop8_lobby_guest_phase(nil) end
end
local function start_new(G)
    local grm = sdk.get_managed_singleton("app.Ch10GameRecordManager")
    if grm and G.params.diff then
        pcall(grm.call, grm, "setDifficulty", G.params.diff, false)
        pcall(grm.call, grm, "setDifficultyForTakeOver", G.params.diff)
    end
    coop8_lobby_auto_new_t = os.clock()                  -- (coop8_own_new_game: a new game of ours, from the menu)
    if not jump("requestNewGameJumpCh10", FIRST_CHAPTER, true) then
        done("the game didn't take the new game")
        say("Couldn't start " .. G.host .. "'s new game: pick New Game here")
        return
    end
    -- (its checkpoints don't go to our own Rose autosave: a co-op world with no co-op save yet, as in the main story)
    if coop8_coopsave_enter then coop8_coopsave_enter(coop8_coopsave_host and coop8_coopsave_host() or nil, nil, false, true) end
    if coop8_hostworld then coop8_hostworld.host = G.host end
    G.phase, G.t = "load", os.clock()
    say("Starting " .. G.host .. "'s new game in Shadows of Rose")
end
local function ask_world(G)
    G.phase, G.t, G.said = "world", os.clock(), os.clock()
    say("Getting " .. G.host .. "'s world...")
    coop8_hostworld_ask("starting Shadows of Rose with the host", G.host, function(ok, why)
        if R.go ~= G or coop8_rose_gen ~= GEN then return end
        if not ok then
            done("no host's world: " .. tostring(why))
            if coop8_lobby_set_ready then coop8_lobby_set_ready(false) end        -- (there is no Ready here: picked anew at the main menu)
            say("Couldn't get " .. G.host .. "'s world (" .. tostring(why) .. "). Go back to the main menu and pick Ready, or start here on your own.")
            return
        end
        G.phase, G.t = "here", os.clock()
    end, "rose")
end
local function load_world(G)
    G.phase, G.t = "load", os.clock()
    say("Loading " .. G.host .. "'s world...")
    local function no(w) done("the host's world didn't load: " .. tostring(w)) say("Couldn't load " .. G.host .. "'s world. Leave the session and join again.") end
    if not coop8_hostworld_load_rose(function(yes, w) if not yes and R.go == G then no(w) end end) then no("not taken") end
end
-- One of the game's screens over her menu (Load Game, the difficulty, a question), or a save being read: a start by script waits,
-- as at the main menu (review 2026-12-22: it would have torn the player's own pick down). true: not now
local function wait_screen(G, now)
    local over = false
    if coop8_lobby_screens_over then over = coop8_lobby_screens_over() end
    if over == nil then                                        -- (can't be read this time: again, for 2 s)
        G.unread = (G.unread or 0) + 1
        over = G.unread < 10
    else G.unread = 0 end
    if over and type(over) == "string" and now - (G.over_said or -100) > 6 then
        G.over_said = now
        log("waiting: " .. over .. " is open")
        say(G.host .. " started: close this screen to follow")
    end
    return over ~= false or coop8_lobby_loading ~= nil and coop8_lobby_loading() == true
end
-- coop8_lobby.lua: the host started, or plays, Shadows of Rose, and we follow. params: coop8_rose_params
function coop8_rose_follow(host, params)
    if R.go then log("already following a start") return end
    local at = coop8_rose_menu() and "rose" or "main"
    local way = coop8_rose_way({ at = at, owned = coop8_rose_owned(), new = params.new })
    if way == "not owned" then
        say(host .. " is playing Shadows of Rose. You need the Winters' Expansion to join.")
        return
    end
    R.go = { phase = "open", host = host, params = params, t = os.clock() }
    if coop8_lobby_guest_phase then coop8_lobby_guest_phase("rose", host) end
    if way == "open" then
        say(host .. " started Shadows of Rose: joining")
        if not coop8_rose_open_menu() then done("the expansion's menu didn't open") say("Couldn't open Shadows of Rose") end
    end
end
local function step(now)
    local G = R.go
    if not G then return end
    if now < G.t then G.t = now end
    if not coop8_session or coop8_session().state ~= "joined" then
        if G.phase == "world" and coop8_hostworld_cancel then coop8_hostworld_cancel("left the session") end
        done("no longer in the session")
        return
    end
    if coop8_in_play and coop8_in_play() == true then
        if G.phase == "world" and coop8_hostworld_cancel then coop8_hostworld_cancel("in play") end
        done("into the game")
        return
    end
    local menu = coop8_rose_menu()
    if G.phase == "open" then
        if not menu then
            G.menu_t = nil
            if now - G.t > MENU_FOR then done("the expansion's menu never came") say("Couldn't open Shadows of Rose") end
            return
        end
        G.menu_t = G.menu_t or now
        if now - G.menu_t < MENU_SETTLE or wait_screen(G, now) then return end
        local way = coop8_rose_way({ at = "rose", owned = true, new = G.params.new, own = coop8_join_world == "own" })
        if way == "new" then start_new(G)
        elseif way == "own" then done("our own save (F9: Joining)") say(G.host .. " is playing: pick Continue here to join")
        else ask_world(G) end
    elseif G.phase == "world" then
        if not menu then
            coop8_hostworld_cancel("the player started on their own")
            done("the player started on their own")
        elseif now - G.said > 6 or now < G.said then
            G.said = now
            local pct, busy = coop8_hostworld_progress()
            if busy == "scene" then say("Waiting for " .. G.host .. ": they're in a cutscene")
            elseif busy == "loading" then say("Waiting for " .. G.host .. ": their game is loading")
            else say("Getting " .. G.host .. "'s world..." .. (pct and (" " .. pct .. "%") or "")) end
        end
    elseif G.phase == "here" then
        if not menu then done("the player started on their own")
        elseif not wait_screen(G, now) then load_world(G) end
    elseif G.phase == "load" and menu and now - G.t > STUCK then
        if coop8_hostworld_disarm then coop8_hostworld_disarm("still at the expansion's menu") end
        done("still at the expansion's menu")
        say("Couldn't start: pick New Game or Continue here to join " .. G.host)
    end
end
local step_t = -100
re.on_frame(function()
    if coop8_rose_gen ~= GEN or not R.go then return end
    local now = os.clock()
    if now - step_t < 0.2 and now >= step_t then return end
    step_t = now
    local ok, err = pcall(step, now)
    if not ok then pcall(done, "step error: " .. tostring(err)) R.go = nil end
end)
log("loaded (generation " .. GEN .. ")")
