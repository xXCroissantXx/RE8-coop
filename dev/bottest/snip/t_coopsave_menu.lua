-- t_coopsave_menu.lua (dev test): which save a load goes to, and the Co-op page's "Continue co-op game" (coop8_coopsave.lua).
-- The stamps, the list, the session and the game's Continue are stood in for: nothing is loaded.
if not (coop8_coopsave_load_next and coop8_coopsave_to_load and coop8_coopsave_aim and coop8_coopsave_join and coop8_coopsave_menu_line) then return "FAIL coop8_coopsave's loading missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (ok and "" or " (wanted " .. tostring(want) .. ")")
end
local C = coop8_coopsave
local now_file = fs.read("coop8_coopsave_now.txt")
local was = { coop = C.coop, host = C.host, slot = C.slot, alone = C.alone, list = C.list }
local stamps_f, play_f, call_f, fake, say_f, gap = coop8_coopsave_stamps, coop8_in_play, coop8_gamemenu_call, coop8_session_fake, coop8_join_say, coop8_lobby_friend_name
local stamps, play, calls, said = nil, false, {}, {}
local started = true
local settled, settled_f = true, coop8_lobby_menu_settled
local ok, err = pcall(function()
    coop8_coopsave_stamps = function() return stamps end
    coop8_in_play = function() return play end
    coop8_gamemenu_call = function(_, n) calls[#calls + 1] = n return started end
    coop8_join_say = function(t) said[#said + 1] = t end
    coop8_lobby_friend_name = function(id) return id == "h2" and "Bob" or nil end
    coop8_lobby_menu_settled = function() return settled end
    local function E(host, stamp) return { host = host, stamp = stamp, chapter = "Chapter2_2", step = 1 } end
    local LIST = { [7] = E("h1", 50), [9] = E("h2", 60), [12] = E("h1", 40) }
    local USED = { [0] = 55, [3] = 45, [7] = 50, [9] = 60, [12] = 40 }
    C.list, stamps = LIST, USED
    coop8_coopsave_leave("test")
    -- one load, once
    coop8_coopsave_load_next(7)
    check("the next load goes there", coop8_coopsave_to_load(-1), 7)
    check("  once", coop8_coopsave_to_load(-1), -1)
    coop8_coopsave_load_next(7)
    check("a slot the player picked stays", coop8_coopsave_to_load(3), 3)
    check("  and ours is off", coop8_coopsave_to_load(-1), -1)
    coop8_coopsave_load_next(7)
    C.next.t = C.next.t - 121
    check("too long ago", coop8_coopsave_to_load(-1), -1)
    coop8_coopsave_load_next(7) coop8_coopsave_load_next(nil)
    check("called off", coop8_coopsave_to_load(-1), -1)
    -- joining from the main menu
    local function aimed(which, host) coop8_coopsave_aim(which, host) return coop8_coopsave_to_load(-1) end
    check("joining h1: their newest co-op save", aimed("coop", "h1"), 7)
    check("joining h2, which is the newest save anyway", aimed("coop", "h2"), 9)
    check("joining h3: the newest own save", aimed("coop", "h3"), 0)
    check("host unknown: the newest own save", aimed("coop", nil), 0)
    check("on our own save", aimed("own", "h1"), 0)
    C.list = {}
    check("no co-op saves: as the game does", aimed("own", "h1"), -1)
    C.list, stamps = LIST, nil
    check("the slots can't be read: as the game does", aimed("coop", "h1"), -1)
    stamps = USED
    -- (no autosave: the game's own Continue finds nothing, so the slot is always named; split screen's player 2, 2026-12-26)
    C.list, stamps = {}, { [1] = 40, [6] = 50 }
    check("no autosave, own saves: the newest", aimed("own", "h1"), 6)
    C.list, stamps = LIST, { [7] = 50, [12] = 40 }
    check("no autosave, a co-op save with them", aimed("coop", "h1"), 7)
    check("no autosave, only co-op saves, on our own: the newest", aimed("own", "h1"), 7)
    stamps = USED
    -- joining in play: our things as they are now (true), or the co-op save's
    local function join(host) local keep = coop8_coopsave_join(host) return tostring(keep) .. " " .. coop8_coopsave_to_load(-1) end
    check("from our own game, a co-op save there", join("h1"), "false 7")
    check("from our own game, none with them", join("h3"), "true -1")
    check("host unknown", join(nil), "true -1")
    coop8_coopsave_enter("h1", 7, true)
    check("from the co-op save with them", join("h1"), "true -1")
    check("from one with somebody else", join("h2"), "false 9")
    check("  and none with the new one: the own save's things", join("h3"), "false 0")
    -- a Restart
    coop8_coopsave_restart()
    check("a Restart in a co-op save", coop8_coopsave_to_load(-1), 7)
    stamps = { [0] = 55, [7] = 51 }
    coop8_coopsave_restart()
    check("  saved, but not listed yet: that slot all the same", coop8_coopsave_to_load(-1), 7)
    stamps = USED
    coop8_coopsave_leave("test")
    coop8_coopsave_restart()
    check("a Restart in our own game, a co-op save the newest: our own", coop8_coopsave_to_load(-1), 0)
    stamps = { [0] = 70, [7] = 50, [9] = 60 }
    coop8_coopsave_restart()
    check("  our own the newest: as the game does", coop8_coopsave_to_load(-1), -1)
    stamps = USED
    coop8_coopsave_enter("h3", nil, false)
    coop8_coopsave_restart()
    check("  in a host's world without a co-op save: not another one's", coop8_coopsave_to_load(-1), 0)
    coop8_coopsave_enter("h1", 7, false)
    coop8_coopsave_load_next(nil)
    coop8_coopsave_restart()
    check("a Restart in the host's world, with a co-op save", coop8_coopsave_to_load(-1), 7)
    coop8_coopsave_leave("test")
    -- the line
    local l = coop8_coopsave_menu_line()
    check("the line", l and (l.label .. " / " .. tostring(l.value) .. " / " .. l.hint), "Continue co-op game / Slot 9 / Your co-op save with Bob.")
    C.list = { [7] = E("h1", 50) }
    l = coop8_coopsave_menu_line()
    check("a host whose name isn't known", l and l.hint, "Your co-op save with a friend.")
    play = true
    check("not in play", coop8_coopsave_menu_line(), nil)
    play = false
    l.run()
    check("it runs the game's Continue", calls[#calls], "onContinueDecide")
    check("  on that slot", coop8_coopsave_to_load(-1), 7)
    started = false
    l.run()
    check("Continue didn't start: off again", coop8_coopsave_to_load(-1), -1)
    -- audit 2026-12-18: the title screen still closing (coop8_lobby.lua's 1.5 s): a start by script then leaves it half
    -- destroyed, and the next trip to the main menu stays black. The line waits like the guest's own start does.
    started, settled = true, false
    local n, m = #calls, #said
    l.run()
    check("the title still closing: no start", #calls, n)
    check("  no load aimed", coop8_coopsave_to_load(-1), -1)
    check("  said so", said[#said], "One moment: the main menu is still opening.")
    check("  once", #said, m + 1)
    settled = true
    l.run()
    check("the menu has settled: it starts", #calls, n + 1)
    coop8_coopsave_load_next(nil)
    check("the lobby says when the menu has settled", type(settled_f), "function")
    -- audit 2026-12-18: the game's Continue asks whether ITS pick is a finished game (canLapNewGame(slot): the New Game+
    -- difficulty screen instead of a load) before it loads. A load aimed at another slot must be asked about that one
    -- (bot A: slot 0 marked finished, "Continue co-op game" aimed at slot 3 -> the difficulty screen; t_lap_aim.py).
    if not (coop8_coopsave_lap_slot and coop8_coopsave_continue) then check("coop8_coopsave_lap_slot / _continue", nil, "functions") else
        check("nothing aimed: the game's own question", coop8_coopsave_lap_slot(0), 0)
        coop8_coopsave_load_next(7)
        check("aimed, but not by our Continue (the load screen, a slot the player picks)", coop8_coopsave_lap_slot(5), 5)
        local during
        coop8_gamemenu_call = function(_, n) calls[#calls + 1] = n during = coop8_coopsave_lap_slot(0) return true end
        check("our Continue ran", coop8_coopsave_continue(), true)
        check("  the menu's own handler", calls[#calls], "onContinueDecide")
        check("  asked about the aimed slot meanwhile", during, 7)
        check("  and till the load is asked for", coop8_coopsave_lap_slot(0), 7)
        check("the load goes there", coop8_coopsave_to_load(-1), 7)
        -- (the game asks twice more right after it has asked for the load, still about its own pick: bot A, 0.1 s later)
        check("  right after it: still about the slot that is loaded", coop8_coopsave_lap_slot(0), 7)
        C.asking.loaded_t = C.asking.loaded_t - 6
        check("  later: the game's own question again", coop8_coopsave_lap_slot(0), 0)
        -- (a finished game aimed at: the difficulty screen first, the load only once a difficulty is picked, and the game asks
        -- again after that load - bot A: picked 7 s later, the question went to its own pick and the save was loaded plainly)
        coop8_coopsave_load_next(7)
        coop8_coopsave_continue()
        C.asking.t, C.next.t = C.asking.t - 60, C.next.t - 60
        check("a minute at the difficulty screen: still about the aimed slot", coop8_coopsave_lap_slot(0), 7)
        check("  the load goes there", coop8_coopsave_to_load(-1), 7)
        check("  and the question after it", coop8_coopsave_lap_slot(0), 7)
        coop8_coopsave_load_next(7)
        coop8_coopsave_continue()
        if not coop8_coopsave_difficulty_cancelled then check("coop8_coopsave_difficulty_cancelled", nil, "a function") else
            coop8_coopsave_difficulty_cancelled()
            check("the difficulty screen backed out of: the question is the game's own", coop8_coopsave_lap_slot(0), 0)
            check("  and no load is aimed any more", coop8_coopsave_to_load(-1), -1)
            coop8_coopsave_load_next(7)
            coop8_coopsave_difficulty_cancelled()
            check("backed out of a difficulty screen that wasn't ours: the aim stays", coop8_coopsave_to_load(-1), 7)
        end
        coop8_coopsave_load_next(7)
        coop8_coopsave_continue()
        check("our Continue, then a slot the player picks after all: theirs", coop8_coopsave_to_load(5), 5)
        check("  asked about as it is", coop8_coopsave_lap_slot(5), 5)
        coop8_coopsave_load_next(7)
        coop8_coopsave_continue()
        coop8_coopsave_load_next(nil)
        check("our Continue, then called off", coop8_coopsave_lap_slot(0), 0)
        coop8_coopsave_load_next(7)
        coop8_coopsave_continue()
        C.asking.t = C.asking.t - 121
        check("our Continue long ago, no load came: the game's own question", coop8_coopsave_lap_slot(0), 0)
        coop8_coopsave_load_next(nil)
        coop8_coopsave_continue()
        check("our Continue with nothing aimed", coop8_coopsave_lap_slot(0), 0)
        coop8_gamemenu_call = function(_, n) calls[#calls + 1] = n return false end
        coop8_coopsave_load_next(7)
        check("Continue didn't run", coop8_coopsave_continue(), false)
        check("  no question re-aimed", coop8_coopsave_lap_slot(0), 0)
        coop8_coopsave_load_next(nil)
        coop8_gamemenu_call = function(_, n) calls[#calls + 1] = n return started end
    end
    stamps = { [0] = 55, [7] = 51 }
    check("saved over: no line", coop8_coopsave_menu_line(), nil)
    stamps = nil
    check("the slots can't be read: no line", coop8_coopsave_menu_line(), nil)
    stamps, C.list = USED, {}
    check("no co-op save: no line", coop8_coopsave_menu_line(), nil)
    -- the page
    C.list = LIST
    coop8_session_fake = { state = "none", owner = "-", error = "-", peer = "-" }
    local function labels() local t = {} for _, x in ipairs(coop8_lobby_root_page().build()) do t[#t + 1] = type(x.label) == "function" and (x.label()) or x.label end return t end
    -- (linked, in play, there's a "World check" line too: the main menu doesn't have it)
    local lines_f = coop8_lobby_session_lines
    coop8_lobby_session_lines = function(m)
        local l = {}
        for _, x in ipairs(lines_f(m)) do if not tostring(type(x.label) == "function" and (x.label()) or x.label):find("^World check") then l[#l + 1] = x end end
        return l
    end
    local okl, t = pcall(labels)
    coop8_lobby_session_lines = lines_f
    if not okl then error(t, 0) end
    check("the page: first line", t[1], "Continue co-op game")
    check("  not too many", #t <= 7, true)
    coop8_session_fake = { state = "joined", owner = "h1", owner_name = "Bot", error = "-", peer = "h1", type = "public", members = 2 }
    check("  in a session: not there", table.concat(labels(), ","):find("Continue co%-op") == nil, true)
end)
coop8_coopsave_stamps, coop8_in_play, coop8_gamemenu_call, coop8_session_fake, coop8_join_say, coop8_lobby_friend_name = stamps_f, play_f, call_f, fake, say_f, gap
coop8_lobby_menu_settled = settled_f
C.coop, C.host, C.slot, C.alone, C.list, C.next = was.coop, was.host, was.slot, was.alone, was.list, nil
pcall(fs.write, "coop8_coopsave_now.txt", now_file or "own\n")
if not ok then bad = bad + 1 out[#out + 1] = "BAD  error: " .. tostring(err) end
local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end
return text
