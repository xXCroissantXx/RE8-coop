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
-- Her chapter start also leaves the game's start-place marker set (PlayerUtility.InitialPositionMarker; the main story's start uses
-- it up, hers doesn't), and a load takes a set marker over the save's place: the next one stood the player at her start, 150 m off
-- (bots 2026-12-22). Arriving at the main menu, a marker still set is always an old one. So is one
-- still set once she is in play (looked at once per arrival: the next chapter's start sets it again): left, the first Restart would start
-- the chapter over.
local function drop_start_marker()
    local m = sdk.find_type_definition("app.PlayerUtility"):get_field("initialPositionMarker")
    m = m and m:get_data(nil)
    if not m or m:get_field("IsSet") ~= true then return end
    m:set_field("IsSet", false)
    log("a start place left over from the last chapter start: forgotten")
end
function coop8_rose_left()
    safe(drop_start_marker)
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
-- Mold (2026-12-22, a walk of the castle in two games: a trigger zone spreads mold over an area, app.SpreadMadTerritory, only in the
-- game whose player walked in; the friend's Rose ran through where it stood). Looked at once a second while in her story: a patch
-- that starts to spread here is told, once:
--   mold <key>        key: its save's Guid, the same in every game (coop8_check_key)
-- and spreads there the game's own way (reqeuestSpread, the game's spelling). One in an area not loaded there: the world check
-- writes it into its record.
local MOLD_EVERY, MOLD_WAIT = 1.0, 60
R.mold, R.mold_wait, R.mold_ours, R.mold_t, R.mold_sent = {}, {}, {}, -100, 0
-- (the mark that a patch spread on a friend's word stands for a few seconds, till it is seen spread: kept for good, a patch we walked
-- into ourselves after a Restart wasn't told; review 2026-12-22)
function coop8_rose_mold_theirs(set_t, now) return set_t ~= nil and now - set_t < 10 and now >= set_t end
function coop8_rose_mold_send(was, now_, applied, settled) return was == false and now_ == true and not applied and settled == true end
local function mold_spread(c)
    return c:get_field("_IsSpreaded") == true or c:get_field("_IsSpreading") == true or c:get_field("_IsSpreadRequested") == true
end
local function mold_key(c)
    local rec = safe(c.call, c, "GetSaveSection")
    return rec and coop8_check_key and coop8_check_key(safe(rec.get_field, rec, "SaveGuid")) or nil
end
local function mold_now()                            -- key -> the patch, asked anew each time (areas unload)
    local out = {}
    local sm = sdk.get_native_singleton("via.SceneManager")
    local scene = sm and sdk.call_native_func(sm, sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = scene and safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.SpreadMadTerritory"))
    for _, c in ipairs(coop8_elements(arr) or {}) do
        local k = mold_key(c)
        if k then out[k] = c end
    end
    return out
end
function coop8_rose_mold_spread(c, why)
    if safe(mold_spread, c) == true then return true end
    local k = mold_key(c)
    if k then R.mold_ours[k] = os.clock() end
    local ok = pcall(c.call, c, "reqeuestSpread(System.Boolean)", true)
    log("mold spreads here too (" .. why .. "), ok=" .. tostring(ok))
    return ok
end
local function mold_ready()
    return coop8_in_play and coop8_in_play() == true and (not coop8_settled or coop8_settled(os.clock()) == true)
end
-- The castle's masks (2026-12-22, bots: A picked one up, both bags got it, and B's count stayed at none): the tree "MaskCounter" counts
-- the masks pressed in its own game only (Zero -> Get 1st -> One -> ... -> Three; InteractCheck on the three pickups), so with the masks
-- shared out neither game got to three. That a mask is taken is shared (coop8_items: its spawn point is done in both), so each game
-- counts those, a step at a time by the tree's own "Get" steps. Forward only: a press here counts before its mask is in the bag.
local MASK_AT, MASK_STEP = { Zero = 0, One = 1, Two = 2 }, { "Get 1st", "Get 2nd", "Get 3rd" }
function coop8_rose_mask_next(node, taken)
    local at = MASK_AT[node or ""]
    if not at or not taken or taken <= at then return nil end
    return MASK_STEP[at + 1]
end
local function mask_step()
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    for _, c in ipairs(coop8_elements(scene and safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.InteractCheckParam"))) or {}) do
        local go = safe(c.call, c, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == "MaskCounter" then
            local taken, list = 0, safe(c.get_field, c, "InteractObjectList")
            for i = 0, (list and safe(list.call, list, "get_Count") or 0) - 1 do
                local u = safe(list.call, list, "get_Item", i)
                local o = u and safe(u.get_field, u, "InteractObj")
                local s = o and safe(o.call, o, "getComponent(System.Type)", sdk.typeof("app.Spawn.ItemSpawnInfo"))
                if s and safe(s.get_field, s, "IsCompleted") == true then taken = taken + 1 end
            end
            local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return end
            local node = safe(bt.call, bt, "getCurrentNodeName", 0)
            local to = coop8_rose_mask_next(node, taken)
            if to then
                local ok = pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", to, 0, nil)
                log("masks: " .. taken .. " taken, counted " .. node .. ": " .. to .. ", ok=" .. tostring(ok))
            end
            return
        end
    end
end
-- The altar in the castle's hall (2026-12-23, bots: the three masks shared out). Ch10_PurificationShardCase: the first press zooms in,
-- shows a message and frees the three slots (Init -> ZoomStart -> InitMessage -> ZoomEnd -> AllSuccessCheck); a mask in each slot
-- (SetMask -> ... -> End) and it opens by itself (CameraReLerp -> EndItemUseSub -> EndItemUse: the crystal can be taken) -> AllEnd, which
-- the story waits for. Nothing of the altar was shared, a placed mask left both bags (coop8_items), and each game waits for its own
-- altar: one player's masks left the friend's altar unfinishable. So its state is told, forward only:
--   altar <1 open, 2 all three placed, 3 the crystal taken> <the masks placed: "A", "BC"... or "-">
-- and taken over here without zoom, message or bag: opened (not by the first press: its end frees all three slots again, a placed one
-- too), a placed mask as after a load (EndFromSave), never in a slot our player is choosing at. All three in, the rest comes by itself.
local ALTAR, SLOT = "Ch10_PurificationShardCase", { A = "sm90_116_MaskA_00", B = "sm90_117_MaskB_00", C = "sm90_118_MaskC_00" }
local STAGE = { ZoomEnd = 1, AllSuccessCheck = 1, CameraReLerp = 2, EndItemUseSub = 2, EndItemUse = 2, AllEnd = 3 }
local PLACED = { SetMask = true, SetMaskZoomEnd = true, CameraReLerp = true, NoneRelerp = true, SetMaskEffect = true, End = true, EndFromSave = true }
local FREE = { None = true, Init = true, InteractCheck = true, ActiveInteract = true }
local ALTAR_EVERY = 0.5
function coop8_rose_altar_say(case, slots)
    local st = STAGE[case or ""]
    if not st then return nil end
    local m = ""
    for _, k in ipairs({ "A", "B", "C" }) do if PLACED[slots[k] or ""] then m = m .. k end end
    return st .. " " .. (m ~= "" and m or "-")
end
function coop8_rose_altar_merge(want, word)
    local st, m = tostring(word):match("^([123]) ([ABC%-]+)$")
    if not st then return want end
    want = want or { stage = 0 }
    want.stage = math.max(want.stage, math.tointeger(tonumber(st)))
    for k in m:gmatch("[ABC]") do want[k] = true end
    return want
end
-- (review 2026-12-23) what a friend who asks is told: ours and what the others told us, placed or not here yet (our hall may not be
-- loaded, and with three or four only the host answers a guest)
function coop8_rose_altar_whole(said, want)
    local w = {}
    for k, v in pairs(want or {}) do w[k] = v end
    w = said and coop8_rose_altar_merge(w.stage and w or nil, said) or w
    if not w.stage or w.stage == 0 then return nil end
    local m = ""
    for _, k in ipairs({ "A", "B", "C" }) do if w[k] then m = m .. k end end
    return w.stage .. " " .. (m ~= "" and m or "-")
end
-- The story reads empty for a frame now and then (1 in ~1500): her story is left when it reads so three times in a row
function coop8_rose_left(readings) return readings >= 3 end
-- { Case = node, A = node, ... } to set here now, or nil
function coop8_rose_altar_next(want, case, slots)
    if not want or not case then return nil end
    local out = {}
    if case == "Init" then
        out.Case = "AllSuccessCheck"
        for k in pairs(SLOT) do out[k] = want[k] and "EndFromSave" or "InteractCheck" end
        return out
    end
    if case == "EndItemUse" and want.stage == 3 then return { Case = "AllEnd" } end
    if STAGE[case] ~= 1 then return nil end
    for k in pairs(SLOT) do if want[k] and FREE[slots[k] or ""] then out[k] = "EndFromSave" end end
    return next(out) and out or nil
end
function R.altar_forget() R.altar_want, R.altar_said, R.altar_t = nil, nil, -100 end
R.altar_forget()
-- A friend's word goes with our own jump (a load, a new game, a Restart: once in play we say hello, and the answer brings it back; one that
-- comes while we load is kept) and with the friend's world; ours with our world. Not whenever we are out of play for a moment: no hello
-- follows that, and a word waiting for the hall was lost.
coop8_world_jump_listeners = coop8_world_jump_listeners or {}
coop8_world_jump_listeners.rose = function()
    if coop8_rose_gen == GEN then R.altar_want = nil end
end
coop8_world_forget = coop8_world_forget or {}
coop8_world_forget.rose = function(whose)
    if coop8_rose_gen ~= GEN then return end
    if whose == "mine" then R.altar_said = nil else R.altar_want = nil end
end
-- What the game saves of such a part is the last state its own marker action named, not where its tree is: set past that action, a friend's
-- mask was saved as an empty slot, with the mask in nobody's bag. The states set here are the ones those actions name.
local MARK = { EndFromSave = true, AllSuccessCheck = true, DisAppear = true }
local function mark_saved(bt, state)
    if not MARK[state] then return end
    local go = safe(bt.call, bt, "get_GameObject")
    local c = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave"))
    if not c or not pcall(c.call, c, "AddPropsBehaviorTreeMarker", state, 0) then log(state .. " not marked for the save") end
end
local function tree_of(scene, name)
    local go = safe(scene.call, scene, "findGameObject(System.String)", name)
    local bt = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return nil end
    return bt, safe(bt.call, bt, "getCurrentNodeName", 0)
end
local function altar_step(now, ready)
    if not R.ch10 then R.altar_play = false return end
    -- a load, the menu: ours is looked at anew from there (the friend's word: see the listeners above)
    local play = coop8_in_play ~= nil and coop8_in_play() == true
    if not play and R.altar_play then R.altar_said = nil end
    R.altar_play = play
    if not play then return end
    if now - R.altar_t < ALTAR_EVERY and now >= R.altar_t then return end
    R.altar_t = now
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local case_bt, case = tree_of(scene, ALTAR)
    if not case_bt or not case then return end                      -- (the hall isn't loaded)
    local bts, slots = { Case = case_bt }, {}
    for k, name in pairs(SLOT) do bts[k], slots[k] = tree_of(scene, name) end
    if not (bts.A and bts.B and bts.C) then return end
    local word = coop8_rose_altar_say(case, slots)
    if word and word ~= R.altar_said and ready then
        -- what a friend told is not told back: only what goes past it
        R.altar_said = word
        local w = R.altar_want
        local new = not w or tonumber(word:sub(1, 1)) > w.stage
        for k in word:sub(3):gmatch("[ABC]") do if not (w and w[k]) then new = true end end
        if new and coop8_send_event then coop8_send_event("altar " .. word) log("altar: " .. word .. " here, told the friend") end
    end
    if not ready then return end
    local to = coop8_rose_altar_next(R.altar_want, case, slots)
    if not to then return end
    local done = {}
    for _, k in ipairs({ "Case", "A", "B", "C" }) do
        if to[k] then
            local ok = pcall(bts[k].call, bts[k], "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", to[k], 0, nil)
            if ok then mark_saved(bts[k], to[k]) end
            done[#done + 1] = k .. " " .. to[k] .. (ok and "" or " failed")
        end
    end
    log("altar, as the friend's: " .. table.concat(done, ", "))
end
-- The three diorama puzzles in House Beneviento (Ch10_DioramaPuzzle_00..02: two, three and four dolls; 2026-12-30, bots). A doll put in is
-- an item slot's use (coop8_gimmicks.lua) and comes in both games. Taken out again - the wrong place, or all of them once it is solved - its item
-- came into both bags, but the doll stood on in the friend's game, where it could be taken a second time. So that is told:
--   doll <puzzle>/<doll> <the state it left: DollSetPoint00InteractCheck, ClearInteractCheck>
-- and the same doll goes there, if it stands in that very place.
local DOLL_WAIT, DOLL_FAR = 5.0, 3.0      -- (DOLL_FAR: s between looks while none of them is loaded)
function coop8_rose_doll_out(was, node)
    if not was or not was:find("InteractCheck$") then return nil end
    return (node == "DisAppear" or node == "CorrectDoll" or tostring(node):find("Release$")) and was or nil
end
function coop8_rose_doll_take(node, left, since)
    if node == nil then return "wait" end
    if node == left then return "out" end
    return since < DOLL_WAIT and "wait" or nil
end
-- its place is freed with it (the game does that as it is taken; the word for the slot only comes from the player who put it in)
function coop8_rose_doll_free(left, doll, place) return left:find("^DollSetPoint") ~= nil and tostring(place):find("^" .. doll .. "%a") ~= nil end
R.doll_was, R.doll_want, R.doll_t = {}, {}, -100
coop8_world_jump_listeners.rose_doll = function() if coop8_rose_gen == GEN then R.doll_was, R.doll_want = {}, {} end end
coop8_world_forget.rose_doll = function(whose)
    if coop8_rose_gen ~= GEN then return end
    if whose == "mine" then R.doll_was = {} else R.doll_want = {} end
end
local function dolls_now(scene)                       -- "<puzzle>/<doll>" -> its tree, the state it is in
    local out = {}
    for i = 0, 2 do
        local pz = safe(scene.call, scene, "findGameObject(System.String)", "Ch10_DioramaPuzzle_0" .. i)
        local c, places, all = pz and pz:call("get_Transform"):call("get_Child"), {}, nil
        while c do
            local n = c:call("get_GameObject"):call("get_Name")
            if n == "Doll" then all = c elseif n:find("^DollSetPoint%d") then places[n] = c:call("get_GameObject") end
            c = c:call("get_Next")
        end
        local d = all and all:call("get_Child")
        while d do
            local go = d:call("get_GameObject")
            local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            if bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 then
                out["0" .. i .. "/" .. go:call("get_Name")] = { bt = bt, node = safe(bt.call, bt, "getCurrentNodeName", 0), places = places }
            end
            d = d:call("get_Next")
        end
    end
    return out
end
local function doll_place_free(id, d, left)
    local go = d.places[left:match("^DollSetPoint%d%d") or ""]
    local bt = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if not bt or not coop8_rose_doll_free(left, id:match("Doll%d%d"), safe(bt.call, bt, "getCurrentNodeName", 0)) then return "-" end
    return tostring(pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "InteractOn", 0, nil))
end
local function doll_step(now, ready)
    if not R.ch10 or not ready then return end
    if not (coop8_in_play and coop8_in_play()) then R.doll_was = {} return end
    if math.abs(now - R.doll_t) < ALTAR_EVERY or R.doll_t > now and R.doll_t - now < DOLL_FAR then return end
    R.doll_t = now
    if not tostring(coop8_current_chapter()):find("^Chapter10_2") then return end
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local all = dolls_now(scene)
    if next(all) == nil then R.doll_t = now + DOLL_FAR - ALTAR_EVERY return end
    for id, d in pairs(all) do
        local w = R.doll_want[id]
        if w then
            w.t = w.t or now
            local what = coop8_rose_doll_take(d.node, w.left, now - w.t)
            if what == "out" then
                local ok = pcall(d.bt.call, d.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "DisAppear", 0, nil)
                if ok then mark_saved(d.bt, "DisAppear") d.node = "DisAppear" R.doll_was[id] = nil end
                log("doll " .. id .. ": the friend took it out of " .. w.left .. ", ok=" .. tostring(ok) .. ", its place free: " .. doll_place_free(id, d, w.left))
            end
            if what ~= "wait" then R.doll_want[id] = nil end
        end
        local left = coop8_rose_doll_out(R.doll_was[id], d.node)
        if left and coop8_send_event then
            coop8_send_event("doll " .. id .. " " .. left)
            log("doll " .. id .. ": taken out of " .. left .. " here, told the friend")
        end
        R.doll_was[id] = d.node
    end
end
local function mold_step(now)
    if now - R.mold_t < MOLD_EVERY and now >= R.mold_t then return end
    R.mold_t = now
    if not tostring(coop8_current_chapter and coop8_current_chapter()):find("^Chapter10") then
        R.ready, R.empty = false, (R.empty or 0) + 1
        if not coop8_rose_left(R.empty) then return end
        R.mold = {}
        if R.ch10 then R.ch10 = false R.altar_forget() end
        return
    end
    R.ch10, R.empty = true, 0
    local ready = mold_ready()
    if ready and not R.ready then safe(drop_start_marker) end
    R.ready = ready
    if ready then mask_step() end
    for k, c in pairs(mold_now()) do
        local was, is = R.mold[k], safe(mold_spread, c)
        if is ~= nil then R.mold[k] = is end
        if coop8_rose_mold_send(was, is, coop8_rose_mold_theirs(R.mold_ours[k], now), ready) and coop8_send_event then
            coop8_send_event("mold " .. k)
            R.mold_sent = R.mold_sent + 1
        end
        local w = R.mold_wait[k]
        if w and (now - w > MOLD_WAIT or (ready and coop8_rose_mold_spread(c, "a friend's, waited for it"))) then R.mold_wait[k] = nil end
    end
end
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "mold altar doll") end
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_rose_gen ~= GEN then return nil end
    local w = coop8_rose_altar_whole(R.altar_said, R.altar_want)
    return w and { "altar " .. w } or nil
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_rose_gen ~= GEN then return end
    local a = tostring(text):match("^altar (.+)$")
    if a then R.altar_want = coop8_rose_altar_merge(R.altar_want, a) return end
    local id, left = tostring(text):match("^doll (0[012]/Doll%d%d) (%w+InteractCheck)$")
    if id then R.doll_want[id] = { left = left } return end
    local k = tostring(text):match("^mold (%x+)$")
    if not k then return end
    local c = mold_now()[k]
    if not (c and mold_ready() and coop8_rose_mold_spread(c, "a friend's")) then R.mold_wait[k] = os.clock() end
end
re.on_frame(function()
    if coop8_rose_gen ~= GEN then return end
    pcall(mold_step, os.clock())
    pcall(altar_step, os.clock(), R.ready == true)
    local ok, err = pcall(doll_step, os.clock(), R.ready == true)
    if not ok and R.doll_err ~= err then R.doll_err = err log("doll: " .. tostring(err)) end
end)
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
