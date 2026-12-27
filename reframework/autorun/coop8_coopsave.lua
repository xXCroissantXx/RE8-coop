-- coop8_coopsave.lua: village-coop, the guest's co-op progress in one of the game's own save slots (2026-12-16, owner:
-- "A real save slot"; design in docs/superpowers/specs/2026-12-16-coop-save-slot-design.md).
--
-- In the host's world (coop8_hostworld.lua) a guest saves at a typewriter into an empty slot: that slot is their co-op
-- save with that host. The game's checkpoints go there too from then on. No save of their own is ever written there:
--   * the list (coop8_coopsaves.txt): the slots that are co-op saves, each with its time stamp. One whose stamp isn't the
--     listed one any more was saved over by the player in their own game (or deleted): theirs again;
--   * the gate (coop8_coopsave_gate), asked at the game's last step before the disk (SaveLoadManager.SaveViaStart, hooked
--     in coop8_hostworld.lua): an empty slot or this host's co-op save, nothing else. What isn't known counts as no.
-- RE8 facts (bot B, 2026-12-16): slot 0 is the autosave, 1 to 20 the player's, -1 the system save (and, in a load, "the
-- newest"); every slot write goes through SaveViaStart; SaveService.findSaveFileDetailTbl(n) has the time stamp.

local GEN = (coop8_coopsave_gen or 0) + 1
coop8_coopsave_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_coopsave] " .. tostring(msg)) end end

-- The slots: 0 the autosave, 1 to 20 the player's. Shadows of Rose (2026-12-22, bots) keeps its own in the same place: 41 its
-- autosave, 42 to 51 the player's (40: its system save). The rules are the same for both; the stamps are always one story's.
local MAIN, ROSE = { auto = 0, first = 1, last = 20 }, { auto = 41, first = 42, last = 51 }
local function slots_of(slot) return math.type(slot) == "integer" and slot >= ROSE.auto and ROSE or MAIN end
local function is_auto(slot) return slot == MAIN.auto or slot == ROSE.auto end
local function is_player(slot)
    if math.type(slot) ~= "integer" then return false end
    local r = slots_of(slot)
    return slot >= r.first and slot <= r.last
end
local PLAYER_SLOTS = {}
for _, r in ipairs({ MAIN, ROSE }) do for n = r.first, r.last do PLAYER_SLOTS[#PLAYER_SLOTS + 1] = n end end
local THE_END = "TheEnd"           -- the place of a finished game, in the list (no chapter has that name)

-- The list and the rules (pure) ------------------------------------------------------------------------------------------
-- { [slot] = { host, stamp, chapter, step } } and its text: "coopsaves 1", then "slot <n> stamp <i> step <n> chapter <c> host <key>"
function coop8_coopsave_parse(text)
    local list = {}
    if type(text) ~= "string" then return list end
    text = text:gsub("^\239\187\191", ""):gsub("\r", "")          -- (a byte-order mark: the file opened and saved in an editor)
    if not (text .. "\n"):find("^coopsaves 1\n") then return list end
    for l in text:gmatch("[^\n]+") do
        local n, stamp, step, chapter, host = l:match("^slot (%d+) stamp (%-?%d+) step (%d+) chapter (%S+) host (%S.*)$")
        n, stamp, step = math.tointeger(tonumber(n)), math.tointeger(tonumber(stamp)), math.tointeger(tonumber(step))
        if n and stamp and step and is_player(n) then list[n] = { host = host, stamp = stamp, chapter = chapter, step = step } end
    end
    return list
end
function coop8_coopsave_write_list(list)
    local out = { "coopsaves 1" }
    for _, n in ipairs(PLAYER_SLOTS) do
        local e = list[n]
        if e then out[#out + 1] = string.format("slot %d stamp %d step %d chapter %s host %s", n, e.stamp, e.step, e.chapter, e.host) end
    end
    return table.concat(out, "\n") .. "\n"
end
-- Is this text a list at all (its first line)? One that isn't - cut off, empty, missing - mustn't count as "no co-op saves".
local function is_list(text)
    return type(text) == "string" and (text:gsub("^\239\187\191", ""):gsub("\r", "") .. "\n"):find("^coopsaves 1\n") ~= nil
end
-- The list from its file, or from the copy kept beside it when the file doesn't read (audit 2026-12-18: the file was the only
-- record of which slots are co-op saves; one bad read made each of them "the player's own", whose checkpoints go to the
-- autosave). -> the list, and where from: "main", "backup" or "none". An emptied list is a list.
function coop8_coopsave_read_list(main, backup)
    if is_list(main) then return coop8_coopsave_parse(main), "main" end
    if is_list(backup) then return coop8_coopsave_parse(backup), "backup" end
    return {}, "none"
end
-- v0.5.19 noted a followed New Game's saves under the host's name: theirs once we see them (id: their Steam id). -> how many. Pure.
function coop8_coopsave_adopt(list, id, name)
    if not id or not id:find("^%d+$") or not name or name == "-" or name == "" or name:find("^%d+$") then return 0 end
    local n = 0
    for _, e in pairs(list) do if e.host == name then e.host, n = id, n + 1 end end
    return n
end
-- the slot's entry, while it still holds what we saw written there
function coop8_coopsave_listed(list, slot, stamp)
    local e = slot ~= nil and list[slot] or nil
    if e and stamp ~= nil and e.stamp == stamp then return e end
    return nil
end
-- the newest co-op save with this host (nil: with anybody). stamps: { [slot] = stamp } of the used slots, nil: not known
function coop8_coopsave_pick(list, stamps, host)
    local best
    for _, n in ipairs(PLAYER_SLOTS) do
        local e = coop8_coopsave_listed(list, n, stamps and stamps[n])
        if e and (host == nil or e.host == host) and (not best or e.stamp > list[best].stamp) then best = n end
    end
    return best
end
-- the newest save that is the player's own (the autosave too). One on the list with another stamp isn't called that.
function coop8_coopsave_own(list, stamps)
    local best
    for n, t in pairs(stamps or {}) do
        if (is_auto(n) or is_player(n)) and not list[n] and (not best or t > stamps[best] or t == stamps[best] and n < best) then best = n end
    end
    return best
end
-- a chapter's main story flow: Chapter2_6 -> c02_6_Main, Chapter1 -> c01_Main, Chapter3_122 -> c03_122_Main
local function main_flow(chapter)
    local a, b = tostring(chapter):match("^Chapter(%d+)_?([%d_]*)$")
    return a and string.format("c%02d%s_Main", tonumber(a), b ~= "" and "_" .. b or "") or nil
end
-- is this world ({ chapter, step, steps }) at an earlier point than the co-op save? Not known: yes (a checkpoint doesn't go over it)
-- The village goes back and forth (2-2 -> 2-6 -> 2-3 -> 2-6 -> 2-4 -> 2-6 -> 2-8 -> 2-6 -> 2-5 -> 2-7): a chapter's number isn't its place
-- in the story. steps (the game's progress list: every flow's step, kept for the chapters the world isn't in) says how far the
-- world went in the save's chapter; the numbers decide only when that says nothing.
-- When the list says nothing - the world made no step in the save's chapter, or that chapter has no main flow (Chapter2_8,
-- 2-8: bot B's list, 2026-12-18, 73 flows, the never-entered ones at 0) - the order the story FIRST enters the chapters decides
-- (PLACE). It was their numbers: the hub (2_6) passed for later than 2-3 / 2-4 / 2-5 and 2-8 for later than 2-5 / 2-7,
-- so a checkpoint could go over a later co-op save; and a save made in 2-8 refused every checkpoint in the factory.
-- (The hub after a save in 2-8 can't be told from the hub before it: behind. A typewriter still saves.)
local PLACE = { Chapter2_1 = 201, Chapter2_2 = 202, Chapter2_6 = 203, Chapter2_3 = 204, Chapter2_4 = 205, Chapter2_8 = 206, Chapter2_5 = 207,
    Chapter2_7 = 208, Chapter3_122 = 301.5 }
local function place(chapter) return PLACE[chapter] or coop8_chapter_rank(chapter) end
function coop8_coopsave_behind(world, entry)
    local a, b = coop8_chapter_rank(world.chapter), coop8_chapter_rank(entry.chapter)
    if a == 0 or b == 0 then return true end
    if a == b then return not world.step or not entry.step or world.step < entry.step end
    if type(world.steps) == "table" and math.type(entry.step) == "integer" then
        local there = math.tointeger(tonumber(world.steps[main_flow(entry.chapter)]))
        if there and there > entry.step then return false end
        if there and there < entry.step then return true end
        if there and there > 0 then return false end          -- (left that chapter where the save is)
    end
    return not (place(world.chapter) > place(entry.chapter))
end
-- May the game write this slot? s: coop (in the host's world or a co-op save), slot, used (nil: not known), entry (listed),
-- host (whose world this is), auto (a checkpoint, not the player), behind. -> true, or false and why
function coop8_coopsave_gate(s)
    if not s.coop then return true end
    if is_auto(s.slot) then return false, "none" end
    if not is_player(s.slot) or s.used == nil then return false, "unknown" end
    if not s.used then if s.host == nil then return false, "unknown" end return true end
    if not s.entry then return false, "own" end
    if s.host == nil or s.entry.host ~= s.host then return false, "host" end
    if s.auto and s.behind then return false, "behind" end
    return true
end

-- Where we are -------------------------------------------------------------------------------------------------------------
-- C.coop: in the host's world, or (alone) in a co-op save; C.slot: the save its checkpoints go to (nil: none yet); C.host:
-- whose world it is. Kept in a file too: "Reset scripts" starts a new Lua state in the middle of it, and the next autosave
-- would write the host's world over the player's own.
local LIST_FILE, NOW_FILE, PENDING_FILE = "coop8_coopsaves.txt", "coop8_coopsave_now.txt", "coop8_coopsave_pending.txt"
local LIST_COPY = "coop8_coopsaves_backup.txt"      -- (written after every good write of the list: coop8_coopsave_read_list)
coop8_coopsave = coop8_coopsave or {}
local C = coop8_coopsave
if not C.list then
    local main, from = safe(fs.read, LIST_FILE), nil
    C.list, from = coop8_coopsave_read_list(main, safe(fs.read, LIST_COPY))
    if from == "backup" then
        log("the list of co-op saves didn't read (" .. (main and #main .. " bytes" or "no file") .. "): its copy is used")
        safe(fs.write, LIST_FILE, coop8_coopsave_write_list(C.list))
    end
end

local SERVICE = sdk.find_type_definition("via.storage.saveService.SaveService")
-- No saves at all? (a friend who has just installed the game, 2026-12-16) Three have to say so: the game's table of slots
-- (used: how many; idle: it isn't reading or writing), its main menu (menu: it offered a save) and the save folder (disk:
-- how many files). One "there is", or one not known: no. mark: in the host's world since all three said so (kept on the disk):
-- the table alone says whether there is one since. Pure: -> true, or false and which one.
function coop8_coopsave_none_rule(a)
    if a.used ~= 0 then return false, "slots" end
    if a.mark == true then return true end
    if a.idle ~= true then return false, "busy" end
    if a.other == true then return true end                -- (the other story's saves are in it: it has been read)
    if a.menu ~= false then return false, "menu" end
    if a.disk ~= 0 then return false, "files" end
    return true
end
-- the save files CoopNet counts (coopnet_status.txt); nil: not known
function coop8_coopsave_disk()
    return math.tointeger(tonumber(("\n" .. (safe(fs.read, "coopnet_status.txt") or "")):match("\nsaveFiles=(%d+)")))
end
-- the game's own table: the used slots' time stamps, those of the story we're in (coop8_rose_here); nil when it can't be read whole
local function here() return coop8_rose_here ~= nil and coop8_rose_here() == true and ROSE or MAIN end
local function table_stamps(r)
    local ok, out = pcall(function()
        local find, t = SERVICE:get_method("findSaveFileDetailTbl"), {}
        for n = r.auto, r.last do
            local d = find:call(nil, n)
            if d then
                local empty = d:call("get_EmptyData")
                if type(empty) ~= "boolean" then error("EmptyData", 0) end
                if not empty then t[n] = math.tointeger(d:call("get_LastUpdateTimeStamp")) or error("time stamp", 0) end
            end
        end
        return t
    end)
    return ok and out or nil
end
local function none(t, r)
    local a = { other = t ~= nil and next(t) == nil and next(table_stamps(r == ROSE and MAIN or ROSE) or {}) ~= nil, used = t and 0, idle = safe(function() return SERVICE:get_method("get_SaveState"):call(nil) end) == 1,
        menu = coop8_lobby_menu_save and safe(coop8_lobby_menu_save), disk = coop8_coopsave_disk(),
        mark = coop8_hostworld ~= nil and coop8_hostworld.borrowed == true and coop8_hostworld.nosave == true }
    for _ in pairs(t or {}) do a.used = a.used + 1 end
    if t and a.used > 0 and coop8_hostworld_has_save then coop8_hostworld_has_save() end
    local yes, why = coop8_coopsave_none_rule(a)
    if t and a.used == 0 then                            -- (a friend's log says which of them wasn't sure)
        local line = string.format("no used slot: %s (idle %s, menu offers a save %s, files %s)", yes and "a player without saves" or "not sure, " .. why,
            tostring(a.idle), tostring(a.menu), tostring(a.disk))
        if line ~= C.none_said then C.none_said = line log(line) end
    end
    return yes
end
function coop8_coopsave_none() local r = here() return none(table_stamps(r), r) end
-- the used slots' time stamps, 0 to 20: { [slot] = stamp }; empty only for a player who surely has no saves; nil when the
-- game's table can't be read whole, or isn't read yet
-- slot: those of that slot's story, wherever we are (nil: the story we're in)
function coop8_coopsave_stamps(slot)
    local r = slot and slots_of(slot) or here()
    local t = table_stamps(r)
    if t and next(t) ~= nil then
        if coop8_hostworld_has_save then coop8_hostworld_has_save() end
        return t
    end
    return t and none(t, r) and t or nil
end
-- Whose world: the session's host, or without a session the friend CoopNet talks to (status: for the tests). nil: not known.
function coop8_coopsave_host(status)
    local s = not status and coop8_session and coop8_session() or nil
    if s and s.state == "joined" and s.owner and s.owner ~= "-" then
        if C.adopted ~= s.owner and coop8_coopsave_adopt_now then coop8_coopsave_adopt_now(s.owner, s.owner_name) end
        return s.owner
    end
    local peer = ("\n" .. (status or safe(fs.read, "coopnet_status.txt") or "")):match("\npeer=(%S+)")
    peer = peer and peer:gsub("^steam:", "")
    if not peer or peer == "-" or peer == "0" then return nil end
    return peer
end
local function write_now()
    safe(fs.write, NOW_FILE, C.coop and string.format("coop %s %d %s\n", C.slot or "-", C.alone and 1 or 0, C.host or "-") or "own\n")
end
-- slot nil: the host's own co-op save, if there is one; fresh: none (a new game with the host: no co-op save yet)
function coop8_coopsave_enter(host, slot, alone, fresh)
    if slot == nil and host ~= nil and not fresh then slot = coop8_coopsave_pick(C.list, coop8_coopsave_stamps(), host) end
    C.coop, C.host, C.slot, C.alone, C.said_behind, C.from, C.tell = true, host, slot, alone == true, nil, nil, nil
    C.fresh = fresh == true or nil       -- (till its first save: coop8_coopsave_fresh_with)
    write_now()
    log((alone and "in a co-op save" or "in the host's world") .. (slot and ": saves go to slot " .. slot or ": no co-op save yet"))
end
-- In a new game with that host, nothing of it saved yet? (review 2026-12-22: the host's world loaded again in it - a Restart - took up
-- an older co-op save with the same host: the new game's checkpoints and things would have gone over that one)
function coop8_coopsave_fresh_with(host)
    return C.coop == true and C.fresh == true and C.slot == nil and not C.alone and host ~= nil and C.host == host
end
function coop8_coopsave_leave(why)
    if C.coop then log("our own game again: " .. why) end
    C.coop, C.host, C.slot, C.alone, C.landing, C.from, C.tell = false, nil, nil, nil, nil, nil, nil
    write_now()
end
function coop8_coopsave_restore()
    local slot, alone, host = (safe(fs.read, NOW_FILE) or ""):match("^coop (%S+) (%d) (%S[^\r\n]*)")
    C.coop, C.alone = slot ~= nil, alone == "1"
    C.slot, C.host = math.tointeger(tonumber(slot)), host ~= "-" and host or nil
end
if C.coop == nil then coop8_coopsave_restore() end
-- A save slot was loaded and not changed for the host's world: a co-op save, or the player's own? (-1: the newest one)
-- The player's own game saved over a co-op slot takes it off the list. So one still there with another stamp was saved by a
-- game that couldn't (another PC through Steam Cloud, the mod off): in doubt it is co-op, and no checkpoint is written.
-- Which save is it? -> "coop" (a listed slot holding what we saw written), "changed" (listed, another stamp), "own", or "doubt"
-- (the game doesn't say which slot - the field unreadable, or -1 with no table to look in - and there are co-op saves: taken
-- for the player's own, a co-op save's world would send its checkpoints over the player's autosave); and the slot. Pure.
function coop8_coopsave_loaded_kind(list, stamps, slot)
    if slot == -1 and stamps then
        slot = nil
        for n, t in pairs(stamps) do if slot == nil or t > stamps[slot] then slot = n end end
    end
    if math.type(slot) ~= "integer" or slot < 0 then
        if next(list) == nil then return "own", nil end
        return "doubt", nil
    end
    local e = list[slot]
    if not e then return "own", slot end
    if not stamps or stamps[slot] == e.stamp then return "coop", slot end
    return "changed", slot
end
function coop8_coopsave_loaded(slot)
    coop8_coopsave_settle()
    local stamps = coop8_coopsave_stamps()
    local was = C.coop and C.alone and C.slot or nil
    local kind, asked = nil, slot
    kind, slot = coop8_coopsave_loaded_kind(C.list, stamps, slot)
    local e = slot and C.list[slot]
    if kind == "doubt" then
        coop8_coopsave_enter(nil, nil, true)
        C.landing = true
        log("a save was loaded and the game doesn't say which slot (" .. tostring(asked) .. "): nothing is saved till the next load")
        C.tell = "The mod couldn't tell which save this is. Nothing is saved until you load a save again."
    elseif kind == "coop" then
        coop8_coopsave_enter(e.host, slot, true)
        C.landing = true             -- (the main menu's player is still there for a moment)
        if e.chapter == THE_END then          -- (the game starts a New Game+ from it)
            C.said_behind = true
            C.tell = "This is a new game from your finished co-op save (slot " .. slot .. "). Checkpoints aren't saved: save at a typewriter, in an empty slot."
        elseif was ~= slot then C.tell = "You're in your co-op save (slot " .. slot .. "). Checkpoints save there." end
    elseif kind == "changed" then
        coop8_coopsave_enter(e.host, slot, true)
        C.slot, C.from, C.landing = nil, slot, true
        write_now()
        log("slot " .. slot .. " has another time stamp than on the list: nothing is saved over it")
        C.tell = "Slot " .. slot .. " was saved since by a game without this PC's co-op list. Checkpoints aren't saved: save at a typewriter, in an empty slot."
    else coop8_coopsave_leave("slot " .. tostring(slot) .. " loaded") end
end

-- in play after that load: what to tell the player, once
function coop8_coopsave_landed()
    local t = C.tell
    C.tell = nil
    return t
end

-- Loading ------------------------------------------------------------------------------------------------------------------
-- The game's own Continue and Restart ask for slot -1: the game picks the save, from the disk (bots, 2026-12-16; not always the newest).
local AIM_FOR = 120                -- s the next load may take to come
function coop8_coopsave_load_next(slot) C.next, C.asking = slot and { slot = slot, t = os.clock() } or nil, nil end
-- Back at the main menu straight from Shadows of Rose, the game's Continue still means HER last save (41) and fails on it ("Failed
-- to load saved data", bots 2026-12-22): the newest main-story slot is meant, as in a game just started. Pure.
function coop8_coopsave_menu_slot(slot, stamps, main_menu)
    if not main_menu or math.type(slot) ~= "integer" or slot < ROSE.auto or slot > ROSE.last then return slot end
    return coop8_coopsave_own({}, stamps) or slot
end
local function menu_slot(slot)
    if math.type(slot) ~= "integer" or slot < ROSE.auto then return slot end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local to = coop8_coopsave_menu_slot(slot, coop8_coopsave_stamps(), stm ~= nil and safe(stm.call, stm, "get_CurrentView") == "MainMenu")
    if to ~= slot then log("the main menu means slot " .. slot .. " (Shadows of Rose): slot " .. to) end
    return to
end
-- A load is asked for (StartLoad): the slot it goes to. One the player picked stays.
function coop8_coopsave_to_load(slot)
    slot = menu_slot(slot)
    local n = C.next
    C.next = nil
    if not n or slot > 0 and not is_auto(slot) or os.clock() - n.t > AIM_FOR or os.clock() < n.t then C.asking = nil return slot end
    if C.asking then C.asking.loaded_t = os.clock() end
    log("this load goes to slot " .. n.slot)
    return n.slot
end
-- The game's Continue asks whether ITS OWN pick is a finished game (GameRecordManager.canLapNewGame(slot)): once before it
-- asks for the load, and again 0.1 s after, with isLapContinuousGame(slot) (bot A 2026-12-18, lap_look.py). A finished one
-- gets the New Game+ difficulty screen first; the load, and the questions after it, come once a difficulty is picked.
-- A load aimed at another slot must be asked about THAT slot: with slot 0 marked finished, "Continue co-op game" aimed at
-- slot 3 gave the difficulty screen; picked, the co-op save was loaded and a New Game+ made of it. So, for a Continue of ours
-- (C.asking): as long as the aim lasts, and ASK_AFTER s after the load is asked for. A slot the player picks on the load
-- screen is asked about as it is; a difficulty screen backed out of calls the aim off (the next Continue is the player's).
local ASK_AFTER = 5
function coop8_coopsave_continue()          -- the menu's own Continue, by us -> did it run?
    C.asking = C.next and { slot = C.next.slot, t = os.clock() } or nil
    local ok = coop8_gamemenu_call ~= nil and coop8_gamemenu_call("main", "onContinueDecide") == true
    if not ok then C.asking = nil end
    return ok
end
function coop8_coopsave_lap_slot(slot)      -- the slot the game's question is to be about
    slot = menu_slot(slot)
    local a, now = C.asking, os.clock()
    if not a then return slot end
    local t, life = a.loaded_t or a.t, a.loaded_t and ASK_AFTER or AIM_FOR
    if now - t > life or now < t then C.asking = nil return slot end
    return a.slot
end
function coop8_coopsave_difficulty_cancelled()        -- (GUIMainMenu.onCancelDifficulty: coop8_hostworld.lua's hook)
    if not C.asking then return end
    log("the difficulty screen was backed out of: the load aimed at slot " .. tostring(C.asking.slot) .. " is off")
    coop8_coopsave_load_next(nil)
end
local function aim_own(stamps)
    local slot, newest = coop8_coopsave_own(C.list, stamps), coop8_coopsave_own({}, stamps)
    -- (no co-op save is newer: the game finds it itself; but its Continue wants an autosave, and co-op saves never go there)
    if newest and not stamps[MAIN.auto] then slot = slot or newest elseif slot == newest then slot = nil end
    coop8_coopsave_load_next(slot)
end
-- The main menu's Continue, joining: which "coop" (the host's world comes: our co-op save with them, for its things) or "own"
function coop8_coopsave_aim(which, host)
    local stamps = coop8_coopsave_stamps()
    local slot = which == "coop" and host ~= nil and coop8_coopsave_pick(C.list, stamps, host) or nil
    if slot then coop8_coopsave_load_next(slot) else aim_own(stamps) end
    return slot
end
-- the co-op save whose things come, if the host's world were loaded in play now (nil: our things as they are, or our own)
function coop8_coopsave_things(host)
    if host == nil or (C.coop and C.host == host) then return nil end
    return coop8_coopsave_pick(C.list, coop8_coopsave_stamps(), host)
end
-- the question's hint
function coop8_coopsave_join_hint(host)
    local slot = coop8_coopsave_things(host)
    if slot then return "You get the items of your co-op save (slot " .. slot .. ")." end
    if C.coop and host ~= nil and C.host ~= host then return "You get the items of your own save." end
    return "You keep your items."
end
-- The host's world is to be loaded in play. true: with our things as they are now; false: with those of the save aimed at.
function coop8_coopsave_join(host)
    coop8_coopsave_load_next(nil)
    if host == nil or (C.coop and C.host == host) then return true end
    local slot = coop8_coopsave_things(host)
    if slot then coop8_coopsave_load_next(slot) return false end
    if not C.coop then return true end
    aim_own(coop8_coopsave_stamps())                                                   -- (somebody else's co-op things stay in that save)
    return false
end
function coop8_coopsave_restart()
    local stamps = coop8_coopsave_stamps()
    local slot = C.coop and (C.slot or C.from) or nil
    if slot and stamps and stamps[slot] then coop8_coopsave_load_next(slot) else aim_own(stamps) end      -- (never into somebody's co-op save)
end
-- The main menu's Co-op page: playing on in the newest co-op save, on our own.
function coop8_coopsave_menu_line()
    if coop8_in_play and coop8_in_play() == true then return nil end
    local slot = coop8_coopsave_pick(C.list, coop8_coopsave_stamps(), nil)
    if not slot then return nil end
    local who = coop8_lobby_friend_name and coop8_lobby_friend_name(C.list[slot].host)
    return { label = "Continue co-op game", value = "Slot " .. slot, hint = "Your co-op save with " .. (who or "a friend") .. ".", run = function()
        -- (a start by script while the title screen is still closing leaves it half destroyed: coop8_lobby.lua, MENU_SETTLE)
        if coop8_lobby_menu_settled and not coop8_lobby_menu_settled() then
            if coop8_join_say then coop8_join_say("One moment: the main menu is still opening.") end
            return
        end
        coop8_coopsave_load_next(slot)
        if coop8_coopsave_continue() then
            if coop8_join_say then coop8_join_say("Loading your co-op save (slot " .. slot .. ")...") end
            return
        end
        coop8_coopsave_load_next(nil)
        if coop8_join_say then coop8_join_say("Couldn't load slot " .. slot) end
    end }
end

-- Whose Lei, weapons and upgrades (coop8_kit.lua): "own", a co-op save's slot, or nil (the host's world, no co-op save yet)
function coop8_coopsave_kit()
    if C.coop and C.alone and not C.slot then return "none" end       -- (a save in doubt: its own things, nobody's record)
    if C.coop then return C.slot end
    if coop8_hostworld and coop8_hostworld.borrowed then return nil end
    return "own"
end

-- Writing ------------------------------------------------------------------------------------------------------------------
local GAME_SLOT = 2404115129       -- app.SaveLoadType.GameSlot, as StartSave and StartLoad take it
local function name() return coop8_hostworld and coop8_hostworld.host or "the host" end
local function say(text) if coop8_join_say then coop8_join_say(text, true) end log(text) end
-- After the credits no chapter is loaded, and the game offers to save the finished game (app.EndingSaveFlow, there from the
-- credits on: bots, 2026-12-16): the place is THE_END then. (No rank, see coop8_coopsave_behind: any world is behind a finished game.)
function coop8_coopsave_ending()
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    for _, tn in ipairs({ "app.EndingSaveFlow", "app.Ch10EndingSaveFlow" }) do
        local arr = sc and safe(sc.call, sc, "findComponents(System.Type)", sdk.typeof(tn))
        if arr ~= nil and #(safe(coop8_elements, arr) or {}) > 0 then return true end
    end
    return false
end
-- where this world's story is: the chapter, its main flow's step (0: a chapter without one) and the game's progress list
-- ({ flow = step }, for coop8_coopsave_behind); nil: not known
-- The loaded flows read empty for a frame now and then (12 of 17612 frames, bot B 2026-12-16): the chapter is the furthest of
-- three looks, and the step comes from the game's own progress list (what a save holds; it never missed).
function coop8_coopsave_point()
    local ch
    for _ = 1, 3 do
        local c = coop8_current_chapter and coop8_current_chapter()
        if c and (not ch or coop8_chapter_rank(c) > coop8_chapter_rank(ch)) then ch = c end
    end
    if not ch and coop8_coopsave_ending() then return THE_END, 0 end
    local list = ch and coop8_check_story and coop8_check_story() or {}
    if next(list) == nil then return nil end
    local step = 0
    for flow, node in pairs(list) do
        local a, b = flow:match("^c0?(%d+)_(%d)_Main$")
        if not a then a = flow:match("^c0?(%d+)_Main$") end
        if a and "Chapter" .. a .. (b and "_" .. b or "") == ch or coop8_rose_chapter(ch) and flow == main_flow(ch) then step = math.max(step, math.tointeger(tonumber(node)) or 0) end
    end
    return ch, step, list
end
-- A save is asked for (StartSave): a checkpoint in the host's world goes to the co-op save, if there is one.
function coop8_coopsave_to_slot(slot)
    local auto = is_auto(slot)
    C.auto = auto
    if C.coop and auto and C.slot then return C.slot end
    return slot
end
local WHY = { own = "Slot %d is your own save. Pick an empty slot.", host = "Slot %d is your co-op save with another host. Pick an empty slot.",
    unknown = "Slot %d wasn't saved: the mod couldn't tell whose it is." }
local function why_text(why, slot, stamps)
    if (why == "own" or why == "host") and stamps then
        local full = true
        local r = slots_of(slot)
        for n = r.first, r.last do full = full and stamps[n] ~= nil end
        if full and C.slot then return string.format("Slot %d isn't your co-op save with this host. That's slot %d.", slot, C.slot) end
        if full then return "No empty slot left: your progress here can't be saved." end
    end
    return WHY[why] and string.format(WHY[why], slot)
end
local function judge(slot, auto)
    local stamps = coop8_coopsave_stamps()
    local coop = C.coop or (coop8_hostworld ~= nil and coop8_hostworld.borrowed == true)
    local s = { coop = coop, slot = slot, host = C.host, auto = auto, entry = coop8_coopsave_listed(C.list, slot, stamps and stamps[slot]) }
    -- (a slot of the other story's: it isn't in these stamps, and isn't this world's to write)
    if stamps and (not coop or slots_of(slot) == here()) then s.used = stamps[slot] ~= nil end
    local ch, step, steps
    if coop then
        ch, step, steps = coop8_coopsave_point()
        s.behind = s.entry ~= nil and coop8_coopsave_behind({ chapter = ch, step = step, steps = steps }, s.entry)
    end
    local ok, why = coop8_coopsave_gate(s)
    if coop and ok and not ch then ok, why = false, "unknown" end              -- (it couldn't be listed)
    return ok, why, s, stamps, ch, step
end
-- A slot picked at a typewriter: true if it can't be this co-op save's (the player is told; coop8_hostworld.lua closes the screen)
function coop8_coopsave_refused(slot)
    if not C.coop or not is_player(slot) then return false end
    local ok, why, _, stamps = judge(slot, false)
    if ok then return false end
    log("slot " .. slot .. " picked at a typewriter: refused, " .. why)
    say(why_text(why, slot, stamps) or "Slot " .. slot .. " wasn't saved.")
    return true
end
-- The write that is on its way, noted in a file before the disk: a game that dies before it is on the list would find a slot
-- it takes for the player's own (review 2026-12-16). own: the player's own game over a co-op save, which comes off the list.
local function note(p)
    local text = p and string.format("%s slot %d before %s time %d auto %d step %d chapter %s host %s\n", p.own and "own" or "pending", p.slot,
        p.before or "-", os.time(), p.auto and 1 or 0, p.step or 0, p.chapter or "-", p.host or "-") or ""
    safe(fs.write, PENDING_FILE, text)
    if p then return safe(fs.read, PENDING_FILE) == text end
end
function coop8_coopsave_restore_pending()
    local kind, slot, before, t, auto, step, chapter, host = (safe(fs.read, PENDING_FILE) or ""):match(
        "^(%a+) slot (%d+) before (%S+) time (%d+) auto (%d) step (%d+) chapter (%S+) host (%S[^\r\n]*)")
    slot, step = math.tointeger(tonumber(slot)), math.tointeger(tonumber(step))
    if not slot or not step then return end
    C.pending = { own = kind == "own" or nil, slot = slot, before = math.tointeger(tonumber(before)), time = math.tointeger(tonumber(t)), auto = auto == "1",
        step = step, chapter = chapter, host = host, t = os.clock() }
end
-- was this stamp (100 ns since the year 1, this PC's time or UTC) made at that time?
local function made_at(stamp, t)
    local s = (stamp - 621355968000000000) // 10000000 - t
    local zone = os.time(os.date("*t", t)) - os.time(os.date("!*t", t))
    for _, off in ipairs({ 0, zone, zone + 3600, zone - 3600 }) do if math.abs(s - off) <= 120 then return true end end
    return false
end
-- The last step before the disk (SaveViaStart): may this slot be written?
function coop8_coopsave_may_write(slot)
    coop8_coopsave_settle()              -- (a write before this one still on its way: listed first, or its slot reads as the player's own)
    local ok, why, s, stamps, ch, step = judge(slot, C.auto == true)
    local coop = s.coop
    C.last = { slot = slot, ok = ok, why = why }
    if not coop then
        if C.list[slot] or (C.pending and C.pending.slot == slot) then
            C.pending = { own = true, slot = slot, before = stamps and stamps[slot], t = os.clock() }
            note(C.pending)
        end
        if coop8_kit_on_own_write then pcall(coop8_kit_on_own_write, slot, stamps and stamps[slot]) end      -- (which playthrough is in it)
        return true
    end
    if ok then
        local p = { slot = slot, before = stamps[slot], t = os.clock(), auto = s.auto, host = C.host, chapter = ch, step = step }
        if note(p) then C.pending = p else ok, why = false, "unknown" C.last.ok, C.last.why = ok, why end
    end
    log("slot " .. tostring(slot) .. (s.auto and " (a checkpoint)" or "") .. ": " .. (ok and "saved" or "not saved, " .. why))
    if why == "behind" then
        if ch and not C.said_behind then
            C.said_behind = true
            say((name():gsub("^the host", "The host")) .. "'s world is behind your co-op save: checkpoints aren't saved. A typewriter still saves.")
        end
    elseif WHY[why] and not s.auto then
        say(why_text(why, math.tointeger(slot) or -1, stamps))
    end
    return ok
end
-- In the host's world, just arrived: what becomes of our progress
function coop8_coopsave_arrival()
    if not C.host then return "Your game isn't saved here." end
    if not C.slot then return "Save at a typewriter to keep your progress." end
    local ch, step, steps = coop8_coopsave_point()
    if ch and C.list[C.slot] and coop8_coopsave_behind({ chapter = ch, step = step, steps = steps }, C.list[C.slot]) then
        C.said_behind = true
        return "This world is behind your co-op save: checkpoints aren't saved. A typewriter still saves."
    end
    return "Checkpoints save in slot " .. C.slot .. "."
end
local function save_list()           -- -> is it there?
    local text = coop8_coopsave_write_list(C.list)
    safe(fs.write, LIST_FILE, text)
    if safe(fs.read, LIST_FILE) == text then safe(fs.write, LIST_COPY, text) return true end
    log("the list couldn't be written")
    return false
end
function coop8_coopsave_adopt_now(id, host_name)
    if not host_name or host_name == "-" or host_name == "" then return end             -- (not known yet: at the next look)
    C.adopted = id
    local n = coop8_coopsave_adopt(C.list, id, host_name)
    if C.coop and C.host == host_name then C.host = id write_now() end
    if n > 0 then log(n .. " co-op saves noted under the host's name: under their id now") save_list() end
end
-- A slot we let through, once its time stamp has moved: on the list, and where the checkpoints go from now on.
function coop8_coopsave_wrote(p, after)
    if after == nil or after == p.before then return false end
    if p.time and not made_at(after, p.time) then log("slot " .. p.slot .. " was saved at another time than noted: left as it is") return true end
    if p.own then
        C.list[p.slot] = nil
        log("slot " .. p.slot .. ": our own game is there now")
        return save_list()
    end
    if not p.chapter or not p.host then log("slot " .. p.slot .. " written, but not where or whose: not listed") return false end
    local new = C.slot ~= p.slot
    C.list[p.slot] = { host = p.host, stamp = after, chapter = p.chapter, step = p.step }
    local kept = save_list()
    if C.coop and C.host == p.host then
        C.slot = p.slot
        write_now()
        if coop8_kit_on_coop_save then coop8_kit_on_coop_save(p.slot) end
    end
    log("slot " .. p.slot .. " is our co-op save: " .. p.chapter .. " " .. p.step)
    if p.chapter == THE_END then if not p.time then say("Your finished game is saved in slot " .. p.slot .. ".") end
    elseif (new or not p.auto) and not p.time then say("Co-op progress saved in slot " .. p.slot .. ". Checkpoints save there too.") end
    return kept
end
-- what is on its way, looked at now
function coop8_coopsave_settle()
    local p = C.pending
    local stamps = p and coop8_coopsave_stamps(p.slot)            -- (review 2026-12-22: at the main menu a note of Rose's was looked for among the main story's)
    if not p or not stamps then return false end
    local ok, done = pcall(coop8_coopsave_wrote, p, stamps[p.slot])
    if not ok then log("error after a save: " .. tostring(done)) end
    if not (ok and done) then return false end
    C.pending = nil
    note(nil)
    return true
end
local WRITE_FOR = 10               -- s a write may take to show in the game's table
re.on_frame(function()
    local p = C.pending
    if coop8_coopsave_gen ~= GEN or not p then return end
    local now = os.clock()
    if now < p.t then p.t = now end
    if now - p.t < 0.5 or (p.look_t and now - p.look_t < 0.5) then return end
    p.look_t = now
    if safe(function() return sdk.find_type_definition("app.SaveLoadHelper"):get_method("IsNowSave"):call(nil) end) == true then return end
    if p.time and not coop8_coopsave_stamps(p.slot) then p.t = now return end      -- (a game just started: not read yet)
    if not coop8_coopsave_settle() and now - p.t > WRITE_FOR then
        local s = coop8_coopsave_stamps(p.slot)
        C.pending = nil
        if s and s[p.slot] ~= p.before then return log("slot " .. p.slot .. " was written, its note stays") end
        note(nil)
        log("slot " .. p.slot .. " wasn't written")
        if not p.auto and not p.own and not p.time then say("Slot " .. p.slot .. " wasn't saved.") end
    end
end)
if not coop8_coopsave_hooked then
    coop8_coopsave_hooked = true
    -- (its slot changed, never skipped: it returns an object. SaveViaStart's hook is coop8_hostworld.lua's)
    sdk.hook(sdk.find_type_definition("app.SaveLoadManager"):get_method("StartSave"), function(args)
        pcall(function()
            if sdk.to_int64(args[4]) & 0xffffffff ~= GAME_SLOT then return end
            local slot = sdk.to_int64(args[5]) & 0xffffffff
            if slot > 0x7fffffff then slot = slot - 0x100000000 end
            local to = coop8_coopsave_to_slot(slot)
            if to ~= slot then args[5] = sdk.to_ptr(to) end
        end)
    end, function(r) return r end)
    sdk.hook(sdk.find_type_definition("app.SaveLoadManager"):get_method("StartLoad"), function(args)
        pcall(function()
            if sdk.to_int64(args[4]) & 0xffffffff ~= GAME_SLOT then return end
            local slot = sdk.to_int64(args[5]) & 0xffffffff
            if slot > 0x7fffffff then slot = slot - 0x100000000 end
            local to = coop8_coopsave_to_load(slot)
            if to ~= slot then args[5] = sdk.to_ptr(to) end
        end)
    end, function(r) return r end)
end

if not C.pending then coop8_coopsave_restore_pending() end
log("loaded (generation " .. GEN .. ")" .. (C.coop and (C.alone and ", in a co-op save" or ", in the host's world") or ""))
