-- t_finished.lua (dev test): a finished game (2026-12-16). 1: the game starts a New Game+ from a save made after the credits
-- (GameRecordManager.canLapNewGame(slot)): not when the host's world is what that load brings. 2: the save the game offers
-- after the credits, in the host's world: no chapter is loaded there. The mark is set in memory only, all is put back.
local C, W = coop8_coopsave, coop8_hostworld
if not (coop8_hostworld_no_lap and coop8_coopsave_ending) then return "FAIL the finished game's rules missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (ok and "" or " (wanted " .. tostring(want) .. ")")
end
local LIST = "coop8_coopsaves.txt"
local NOW, PEND = "coop8_coopsave_now.txt", "coop8_coopsave_pending.txt"
local files = {}
local COPY = "coop8_coopsaves_backup.txt"          -- (the list's copy, written with it: put back too)
for _, f in ipairs({ LIST, NOW, PEND, COPY }) do files[f] = fs.read(f) end
local was = { coop = C.coop, host = C.host, slot = C.slot, alone = C.alone, list = C.list, said = C.said_behind, tell = C.tell, landing = C.landing, pending = C.pending, auto = C.auto, from = C.from, last = C.last }
local w = { arm = W.arm_t, retry = W.retry_t, landing = W.landing, borrowed = W.borrowed, host = W.host }
local f = { stamps = coop8_coopsave_stamps, say = coop8_join_say, flows = coop8_story_flows, ending = coop8_coopsave_ending }
local said = {}
local grm = sdk.get_managed_singleton("app.GameRecordManager")
local unit = coop8_elements(grm:get_field("SystemSaveDataInstance"):get_field("SaveConvertUnits"))[1]
local mark = unit:get_field("JustAfter")
local function lap() return grm:call("canLapNewGame", 0) end
local ok, err = pcall(function()
    -- the rule
    local now = 1000
    check("an ordinary load", coop8_hostworld_no_lap({ world = true }, now), false)
    check("the host's world asked for", coop8_hostworld_no_lap({ world = true, arm_t = 990 }, now), true)
    check("  long ago, it never came", coop8_hostworld_no_lap({ world = true, arm_t = 100 }, now), false)
    check("it has just gone in", coop8_hostworld_no_lap({ world = true, borrowed = true, landing = true }, now), true)
    check("a Restart in it", coop8_hostworld_no_lap({ world = true, borrowed = true, retry_t = 990 }, now), true)
    check("a save of our own picked there", coop8_hostworld_no_lap({ world = true, borrowed = true }, now), false)
    -- the game's own question
    W.arm_t, W.retry_t, W.landing, W.borrowed = nil, nil, nil, false
    unit:set_field("JustAfter", true)
    check("our own finished game: New Game+, as ever", lap(), true)
    if W.text then
        W.arm_t = os.clock()
        check("the host's world is coming: loaded, no New Game+", lap(), false)
        W.arm_t = nil
    end
    W.landing = { t = os.clock() }
    check("  its records are in", lap(), false)
    W.landing = nil
    check("then as ever again", lap(), true)
    unit:set_field("JustAfter", false)
    W.landing = { t = os.clock() }
    check("an unfinished one", lap(), false)
    W.landing = nil
    unit:set_field("JustAfter", mark)
    -- the place: after the credits
    coop8_join_say = function(t) said[#said + 1] = t end
    check("in play, not the ending", coop8_coopsave_ending(), false)
    local ch0 = coop8_coopsave_point()
    check("  a chapter", ch0 ~= nil and ch0 ~= "TheEnd", true)
    coop8_coopsave_ending = function() return true end
    check("in play it stays the chapter", (coop8_coopsave_point()), ch0)
    coop8_story_flows = function() return {} end
    local ch, step = coop8_coopsave_point()
    check("after the credits", tostring(ch) .. " " .. tostring(step), "TheEnd 0")
    coop8_coopsave_ending = function() return false end
    check("  nothing loaded, not the ending: not known", coop8_coopsave_point(), nil)
    coop8_coopsave_ending = function() return true end
    -- the slots there
    W.host = "Bob"
    coop8_coopsave_stamps = function() return { [0] = 70, [3] = 40, [7] = 50, [9] = 60 } end
    C.list = { [7] = { host = "h1", stamp = 50, chapter = "Chapter3_2", step = 200 }, [9] = { host = "h2", stamp = 60, chapter = "Chapter2_2", step = 10 } }
    coop8_coopsave_enter("h1", nil, false)
    check("an empty slot", coop8_coopsave_refused(5), false)
    check("this host's co-op save", coop8_coopsave_refused(7), false)
    check("another host's", coop8_coopsave_refused(9), true)
    check("a save of our own", coop8_coopsave_refused(3), true)
    coop8_coopsave_to_slot(5)
    check("may be written", coop8_coopsave_may_write(5), true)
    check("  noted as the end", C.pending and C.pending.chapter, "TheEnd")
    local p = C.pending
    said = {}
    coop8_coopsave_wrote(p, 90)
    check("written: listed", C.list[5] and C.list[5].chapter, "TheEnd")
    check("  said", said[#said], "Your finished game is saved in slot 5.")
    C.pending = nil
    check("  kept in the file", (coop8_coopsave_parse(fs.read(LIST))[5] or {}).chapter, "TheEnd")
    -- later: the host plays on in an earlier chapter
    coop8_story_flows = f.flows
    coop8_coopsave_stamps = function() return { [0] = 70, [5] = 90 } end
    coop8_coopsave_enter("h1", nil, false)
    coop8_coopsave_to_slot(0)
    check("no checkpoint over the finished game", coop8_coopsave_may_write(5), false)
    check("  why", C.last.why, "behind")
    -- and on our own: the game makes a New Game+ of it
    coop8_coopsave_loaded(5)
    check("loaded on our own", tostring(C.coop) .. " " .. tostring(C.slot), "true 5")
    check("  said", coop8_coopsave_landed(), "This is a new game from your finished co-op save (slot 5). Checkpoints aren't saved: save at a typewriter, in an empty slot.")
end)
unit:set_field("JustAfter", mark)
coop8_coopsave_stamps, coop8_join_say, coop8_story_flows, coop8_coopsave_ending = f.stamps, f.say, f.flows, f.ending
W.arm_t, W.retry_t, W.landing, W.borrowed, W.host = w.arm, w.retry, w.landing, w.borrowed, w.host
C.coop, C.host, C.slot, C.alone, C.list, C.said_behind, C.tell, C.landing, C.pending, C.auto, C.from, C.last =
    was.coop, was.host, was.slot, was.alone, was.list, was.said, was.tell, was.landing, was.pending, was.auto, was.from, was.last
fs.write(LIST, files[LIST] or "coopsaves 1\n") fs.write(NOW, files[NOW] or "own\n") fs.write(PEND, files[PEND] or "") fs.write(COPY, files[COPY] or "")
if not ok then bad = bad + 1 out[#out + 1] = "BAD  error: " .. tostring(err) end
local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end
return text
