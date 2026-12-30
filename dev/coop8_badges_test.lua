-- python -X utf8 dev/badges_test.py : the pure parts and whole runs of coop8_badges.lua, without the game. From kingkiller1195's test
-- (2026-12-29); the second half is ours: what our mod really gives the script.
local clock, frame, files, sent = 0, nil, {}, {}
os.clock = function() return clock end
local wall = 1000000
os.time = function() return wall + math.floor(clock) end
log = { info = function(m) if m:find("error") then print("FAIL  " .. m) end end }
re = { on_frame = function(f) frame = f end }
json = { dump_file = function(n, t) files[n] = t end }
local G = { playing = true, friends = 1, chapter = "Chapter3_2", world = true }
local screen = { call = function(_, name) if name ~= "get_currentParameter" or not G.rank then return nil end
    return { call = function(_, n) if n == "get_rank" then return G.rank elseif n == "get_isGameOver" then return G.over == true end end } end }
sdk = { get_managed_singleton = function() return { call = function(_, name) return name == "getDifficulty" and 4054003385 or nil end } end,
    get_native_singleton = function() return {} end, find_type_definition = function() return {} end, typeof = function(n) return n end,
    call_native_func = function() return { call = function(_, _, tn) return tn == "app.GUIRogueClearResult" and { screen } or {} end } end }
function coop8_elements(a) return a end
coop8_version, coop8_ev_any = "test", {}
function coop8_ev_words(set, w) set[w] = true end
function coop8_send_event(t) sent[#sent + 1] = t end
function coop8_in_play() return G.playing end
function coop8_friends_here() local o = {} for i = 1, G.friends do o[i] = { k = i } end return o end       -- (linked: anywhere)
function coop8_friends_near() local o = {} for i = 1, G.apart and 0 or G.friends do o[i] = i end return o end       -- (in our chapter)
function coop8_mercs_one_world() return G.world end
function coop8_link_read() return G.link end
function coop8_current_chapter() return G.chapter end
function coop8_coopsave_ending() return G.ending end
function coop8_mercs_stage() return G.merc ~= nil end
function coop8_mercs_at_result() return G.result end
function coop8_mercs_playing_char() return "Chris", 2 end
function coop8_mercs_mgr() return {} end
function coop8_mercs_fld() return G.over end
coop8_mercs = {}
local function run(s) for _ = 1, s * 2 do clock = clock + 0.5 frame() end return files["coop8_badges.json"] end
local bad = 0
local function check(what, ok) if not ok then bad = bad + 1 end print((ok and "ok    " or "FAIL  ") .. what) end
local function handler() return coop8_event_handlers[#coop8_event_handlers] end
local function start()                         -- a new start of the game
    coop8_badges, coop8_badges_gen, coop8_event_handlers, files, sent = nil, nil, nil, {}, {}
    G = { playing = true, friends = 1, world = true } coop8_mercs.run = nil
    dofile(SCRIPT)
end

start()
G.chapter, G.ending = nil, true
local f = run(20) check("a finished save only loaded: nothing", #f.events == 0)
G.chapter, G.ending = "Chapter3_2", false
f = run(100) check("time together in a chapter", f.together.Chapter3_2 >= 85 and f.together.Chapter3_2 <= 100 and next(f.alone) == nil)
G.friends = 0 f = run(40) check("time alone is kept apart", f.alone.Chapter3_2 >= 25 and f.together.Chapter3_2 <= 104)
G.friends, G.chapter = 1, nil f = run(20) check("between two chapters: nothing", #f.events == 0)
G.ending = true f = run(30)
check("the credits: the story, once", #f.events == 1 and f.events[1].what == "story" and f.events[1].last_chapter == "Chapter3_2" and f.events[1].difficulty == 4054003385 and f.events[1].together_s > 80)
check("told to the friends", #sent == 1 and sent[1] == "bdone story -" and coop8_ev_any.bdone)
check("no witness yet", f.events[1].seen == 0)
handler()("bdone story -", 1) handler()("bdone story -", 1) handler()("mtally 1 2 3 4", 1) f = run(4) check("one witness, not two", f.events[1].seen == 1)
G.ending, G.chapter = false, "Chapter10_5" run(60) G.chapter, G.ending = nil, true f = run(10)
check("Shadows of Rose", #f.events == 2 and f.events[2].what == "rose")
G.ending = false coop8_mercs.run = { id = "77", stage = 3 } G.merc = true run(120) G.result = true f = run(20)
local e = f.events[3]
check("a Mercenaries stage, once", #f.events == 3 and e.what == "mercenaries" and e.stage == 3 and e.character == "Chris" and e.together_s >= 115 and e.game_over == false)
handler()("bdone mercenaries 4", 1) f = run(4) check("another stage is no witness", f.events[3] and f.events[3].seen == 0)
handler()("bdone mercenaries 3", 2) f = run(4) check("the same stage is", f.events[3] and f.events[3].seen == 1)
coop8_mercs.run, G.result, G.over = { id = "78", stage = 3 }, false, true run(10) G.result = true f = run(20) check("a lost stage says so", #f.events == 4 and f.events[4].game_over == true)
local runs, n = f.run, f.beat dofile(SCRIPT) f = run(12) check("scripts started again: the same run goes on", f.run == runs and f.beat > n and #f.events == 4)

-- 1. At the credits there is no player: nobody is heard from (friends_here is empty) and coop8_ghost.lua hands no line on. They wait in the link.
start() G.chapter = "Chapter3_2" f = run(60)
G.chapter, G.playing, G.friends, G.ending = nil, false, 0, true
f = run(10) check("at the credits: who was with us just before", f.events[1] and f.events[1].friends == 1)
G.link = "@S1\n1 2 3\n@V\n41\t100\tehp 1 2\n42\t101\tbdone story -\n" f = run(6)
check("a friend's word is heard at the credits", f.events[1] and f.events[1].seen == 1)
G.link = "@V\n42\t101\tbdone story -\n43\t120\t@2 bdone story -\n" f = run(6)
check("a second friend's too, the first not twice", f.events[1] and f.events[1].seen == 2)
start() G.chapter = "Chapter3_2" run(20) G.friends = 0 run(200) G.chapter, G.playing, G.ending = nil, false, true f = run(10)
check("a friend who left long before the end wasn't there", f.events[1] and f.events[1].friends == 0)
-- The same line is handed on once more when a player is there again: long after, it must not witness something new.
start() G.chapter, G.friends = "Chapter3_2", 0 run(10) G.chapter, G.playing = nil, false
G.link = "@V\n7\t100\tbdone story -\n" run(1200) G.chapter, G.playing = "Chapter3_2", true
handler()("bdone story -", 1) run(60) G.chapter, G.playing, G.ending = nil, false, true f = run(10)
check("a line heard at the menu and again in play is one, and old", f.events[1] and f.events[1].seen == 0)
handler()("bdone story -", 1) f = run(4) check("and a new one counts again", f.events[1] and f.events[1].seen == 1)
-- CoopNet started again: its count begins at 1
start() G.chapter = "Chapter3_2" run(20) G.chapter, G.playing, G.friends = nil, false, 0
G.link = "@V\n900\t100\tehp 1\n" run(4) G.ending = true G.link = "@V\n3\t100\tbdone story -\n" f = run(8)
check("the link's count started again", f.events[1] and f.events[1].seen == 1)

-- 2. Linked, but in another chapter
start() G.chapter, G.apart = "Chapter2_1", true f = run(60)
check("a friend in another chapter: alone", f.together.Chapter2_1 == nil and (f.alone.Chapter2_1 or 0) >= 50 and f.friends == 0)

-- 3. Only the last chapter ends a story
start() G.chapter = "Chapter1" run(20) G.chapter, G.ending = nil, true f = run(10)
check("the first chapter, then an ending: nothing", #f.events == 0 and #sent == 0)
start() G.chapter = "Chapter10_3" run(20) G.chapter, G.ending = nil, true f = run(10) check("Shadows of Rose, not its last chapter: nothing", #f.events == 0)

-- 4. The Mercenaries: our own run, and a friend in another one
start() G.merc, coop8_mercs.run = true, { id = "own" } f = run(60) G.result = true f = run(20)
check("a run of our own: nothing", #f.events == 0 and #sent == 0 and next(f.together) == nil and next(f.alone) == nil)
start() G.merc, coop8_mercs.run, G.world = true, { id = "5", stage = 0 }, false run(60) G.result = true f = run(20)
check("a friend not in our run isn't counted", f.events[1] and f.events[1].friends == 0 and f.events[1].together_s == 0)

-- The rank, from the game's own result screen, which opens a moment after the stage is over
start() G.merc, coop8_mercs.run = true, { id = "6", stage = 1 } run(60) G.result = true f = run(4)
check("the result screen isn't open yet: waited for", #f.events == 0)
G.rank = coop8_badges_ranks and coop8_badges_ranks.SS f = run(4) check("the rank", f.events[1] and f.events[1].rank == "SS" and f.events[1].game_over == false)
start() G.merc, coop8_mercs.run = true, { id = "7", stage = 1 } run(60) G.result = true run(2) coop8_mercs.run, G.result = { id = "8", stage = 1 }, false f = run(4)
check("left before it opened: counted, without a rank", #f.events == 1 and f.events[1].rank == nil and f.events[1].stage == 1)
start() G.merc, coop8_mercs.run = true, { id = "9", stage = 2 } run(60) G.result = true run(2) G.merc, coop8_mercs.run, G.result = nil, nil, false f = run(4)
check("the same, to the menu", #f.events == 1 and f.events[1].stage == 2 and f.events[1].together_s >= 50)
print(bad == 0 and "all good" or bad .. " failed")
return bad
