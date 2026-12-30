-- coop8_badges.lua: village-coop, tells the Molded Together launcher what was played together, for its badges.
-- By kingkiller1195 (2026-12-29), fitted to our mod the same day. It only looks and writes one file, reframework/data/coop8_badges.json.
-- It changes nothing in the game. Without the launcher the file is simply never read.
-- Whoever finishes something also tells the friends ("bdone <what> <stage>"): each game that finished the same thing at about the same time
-- counts as a witness of the other's. No names, no Steam IDs.
-- Pure: coop8_badges_step(S, c) -> did something happen; coop8_badges_heard(S, text, from, t, waiting); coop8_badges_link(S, text, t) -> heard one;
-- coop8_badges_match(S) -> changed; coop8_badges_file(S, c)
local GEN = (coop8_badges_gen or 0) + 1
coop8_badges_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_badges] " .. tostring(msg)) end end

local FILE, FORMAT = "coop8_badges.json", 1
local LOOK_EVERY, WRITE_EVERY = 2.0, 10.0  -- s
local SEEN_WITHIN = 900                    -- s: the friend's credits may be watched to the end while ours are skipped
local WITH_WITHIN = 120                    -- s in play: a friend last heard from longer before the end wasn't there for it
local RANK_WAIT = 10                       -- s: the result screen, with the rank, opens a moment after the stage is over
local LAST = { Chapter3_2 = "story", Chapter10_5 = "rose" }     -- (an ending after any other chapter isn't this story's end)
-- app.MercenariesClearRankDefinition: each name's hash
coop8_badges_ranks = { A = 2093878442, B = 2103939685, C = 3566495301, S = 3182188312, SS = 1743823720, SSS = 1209220364 }
local RANK = {}
for k, v in pairs(coop8_badges_ranks) do RANK[v] = k end

-- (kept when the scripts are started again; a new start of the game begins at nothing, with another number)
coop8_badges = coop8_badges or { run = os.time(), beat = 0, together = {}, alone = {}, events = {}, heard = {} }
local S = coop8_badges

-- Pure parts ------------------------------------------------------------------------------------------------------
local function event(S, c, what, more)
    local e = { n = #S.events + 1, t = c.t, what = what, difficulty = c.difficulty, seen = 0 }
    -- (nobody is heard from at the credits, where no player is: who was with us just before)
    local with = S.with and S.play - S.with_at <= WITH_WITHIN and S.with or 0
    e.friends = math.max(c.friends, with)
    for k, v in pairs(more) do e[k] = v end
    S.events[#S.events + 1] = e
    return e
end
local function played(S, c, dt)
    S.play = (S.play or 0) + dt
    if c.friends > 0 then S.with, S.with_at = c.friends, S.play end
end
-- c: now (os.clock), t (os.time), chapter (nil: none is loaded), playing (in play), friends (how many are here with us), ending (the credits'
-- save flow is there), difficulty, merc = { id, stage, char, over, result (the stage's result screen), rank } or nil
function coop8_badges_step(S, c)
    local dt = S.at and c.now > S.at and math.min(c.now - S.at, 2 * LOOK_EVERY) or 0
    S.at = c.now
    local new = nil
    local m, w = c.merc, S.merc_wait
    local function stage_done()
        S.merc_wait = nil
        new = event(S, { t = w.t, friends = w.friends }, "mercenaries", { stage = w.stage, character = w.char, game_over = w.over, rank = w.rank, together_s = math.floor(S.merc_s) })
    end
    if w and (not m or m.id ~= w.id) then stage_done() end          -- (left before the rank was read)
    if m then
        if S.merc_id ~= m.id then S.merc_id, S.merc_s, S.merc_done, S.with = m.id, 0, false, nil end
        if c.playing and not m.result then
            played(S, c, dt)
            if c.friends > 0 then S.merc_s = S.merc_s + dt end
        end
        if m.result and not S.merc_done then
            S.merc_done = true
            S.merc_wait = { id = m.id, stage = m.stage, char = m.char, friends = c.friends, t = c.t, at = c.now }
        end
        w = S.merc_wait
        if w then
            w.over, w.rank = w.over or m.over == true, m.rank
            if m.rank or c.now - w.at >= RANK_WAIT then stage_done() end
        end
        return new
    end
    if c.chapter then
        if S.last ~= c.chapter then S.with = nil end
        S.last, S.ended = c.chapter, false
        if c.playing then
            played(S, c, dt)
            local list = c.friends > 0 and S.together or S.alone
            list[c.chapter] = (list[c.chapter] or 0) + dt
        end
    elseif c.ending and S.last and not S.ended then
        -- Only when its last chapter was played in this run of the game: a finished save that is only loaded gives nothing.
        S.ended = true
        if LAST[S.last] then
            new = event(S, c, LAST[S.last], { last_chapter = S.last, together_s = math.floor(S.together[S.last] or 0), alone_s = math.floor(S.alone[S.last] or 0) })
        end
    end
    return new
end
-- waiting: read in the link while no player was there. The same line is handed on once more when one is: that one is the same, not a new one.
function coop8_badges_heard(S, text, from, t, waiting)
    local what, stage = tostring(text):match("^bdone (%a+) (%S+)$")
    if not what then return false end
    from = from or 1
    if not waiting then
        for _, h in ipairs(S.heard) do
            if h.waiting and h.what == what and h.stage == stage and h.from == from then h.waiting = nil return false end
        end
    end
    S.heard[#S.heard + 1] = { what = what, stage = stage, from = from, t = t, waiting = waiting or nil }
    if #S.heard > 40 then table.remove(S.heard, 1) end
    return true
end
-- Without a player (the credits) coop8_ghost.lua hands no line on: they wait in the link's text, "@V" and then "<n>\t<came at>\t[@<friend> ]<line>".
function coop8_badges_link(S, text, t)
    if not text or text == S.link then return false end
    S.link = text
    local lines, newest, got = false, 0, {}
    for line in text:gmatch("[^\n]+") do
        if line:sub(1, 1) == "@" then lines = line == "@V"
        elseif lines then
            local n, said = line:match("^(%d+)\t[^\t]*\t(.*)$")
            n = tonumber(n)
            if n then
                newest = math.max(newest, n)
                local k, rest = said:match("^@([123]) (.*)$")
                if (rest or said):sub(1, 6) == "bdone " then got[#got + 1] = { n = n, text = rest or said, from = tonumber(k) or 1 } end
            end
        end
    end
    if newest > 0 and newest < (S.link_n or 0) then S.link_n = 0 end          -- (CoopNet started again: its count too)
    local any = false
    for _, g in ipairs(got) do
        if g.n > (S.link_n or 0) and coop8_badges_heard(S, g.text, g.from, t, true) then any = true end
    end
    S.link_n = math.max(S.link_n or 0, newest)
    return any
end
function coop8_badges_match(S)
    local changed = false
    for _, e in ipairs(S.events) do
        local who, n = {}, 0
        for _, h in ipairs(S.heard) do
            if h.what == e.what and h.stage == tostring(e.stage or "-") and math.abs(h.t - e.t) <= SEEN_WITHIN and not who[h.from] then who[h.from], n = true, n + 1 end
        end
        if n > e.seen then e.seen, changed = n, true end      -- (never down again: old lines are forgotten)
    end
    return changed
end
local function whole(list) local o = {} for k, v in pairs(list) do o[k] = math.floor(v) end return o end
function coop8_badges_file(S, c)
    S.beat = S.beat + 1
    return { format = FORMAT, mod = c.mod, run = S.run, beat = S.beat, t = c.t, friends = c.friends, playing = c.playing == true, chapter = c.chapter or "", difficulty = c.difficulty,
        together = whole(S.together), alone = whole(S.alone), events = S.events }
end

-- The game ----------------------------------------------------------------------------------------------------------
local function difficulty(chapter)
    if chapter and chapter:find("^Chapter10_") and coop8_rose_difficulty then return safe(coop8_rose_difficulty) end
    local grm = sdk.get_managed_singleton("app.GameRecordManager")
    return grm and safe(grm.call, grm, "getDifficulty", false) or nil
end
-- the friends here with us: in our chapter, or in our run of The Mercenaries
local function with_us(now)
    local n = 0
    for _, k in ipairs(coop8_friends_near and safe(coop8_friends_near, now) or {}) do
        if not coop8_mercs_one_world or safe(coop8_mercs_one_world, k) == true then n = n + 1 end
    end
    return n
end
-- the game's own result screen: the rank, was it lost (nil: it isn't open yet)
local function result_screen()
    local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = s and s:call("findComponents(System.Type)", sdk.typeof("app.GUIRogueClearResult"))
    for _, d in ipairs(arr and coop8_elements(arr) or {}) do
        local p = d:call("get_currentParameter")
        if p then return RANK[p:call("get_rank")] or "none", p:call("get_isGameOver") == true end
    end
end
local function look(now)
    local c = { now = now, t = os.time(), mod = coop8_version or "-" }
    c.playing = coop8_in_play ~= nil and safe(coop8_in_play) == true
    c.friends = with_us(now)
    if coop8_mercs_stage and safe(coop8_mercs_stage) == true then
        local run = coop8_mercs and coop8_mercs.run
        if run and run.id and run.id ~= "own" then                        -- (a run of our own is nobody else's)
            local ctl = coop8_mercs_mgr and safe(coop8_mercs_mgr, "MercenariesStageController")
            c.merc = { id = tostring(run.id), stage = run.stage, char = coop8_mercs_playing_char and (safe(coop8_mercs_playing_char)) or nil,
                over = ctl ~= nil and coop8_mercs_fld ~= nil and safe(coop8_mercs_fld, ctl, "IsGameOver") == true, result = coop8_mercs_at_result ~= nil and safe(coop8_mercs_at_result) == true }
            if c.merc.result and (S.merc_wait or not S.merc_done or S.merc_id ~= c.merc.id) then
                local ok, rank, over = pcall(result_screen)
                if ok and rank then c.merc.rank, c.merc.over = rank, over end
            end
            c.chapter = "Mercenaries"
        end
        return c                                                         -- (a stage has no difficulty of the story's: the stage says it)
    end
    c.chapter = coop8_current_chapter and safe(coop8_current_chapter) or nil
    if not c.chapter and S.last and not S.ended then c.ending = coop8_coopsave_ending ~= nil and safe(coop8_coopsave_ending) == true end
    c.difficulty = safe(difficulty, c.chapter or S.last)
    return c
end

if coop8_ev_words then coop8_ev_words(coop8_ev_any, "bdone") end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_badges_gen ~= GEN or text:sub(1, 6) ~= "bdone " then return end
    if coop8_badges_heard(S, text, from, os.time()) then log("a friend finished too: " .. text) end
end

local look_t, write_t, errs = -100, -100, 0
re.on_frame(function()
    if coop8_badges_gen ~= GEN then return end
    local now = os.clock()
    if now - look_t < LOOK_EVERY and now >= look_t then return end
    look_t = now
    local ok, err = pcall(function()
        local c = look(now)
        local e = coop8_badges_step(S, c)
        if e then
            log("finished: " .. e.what .. ", stage " .. tostring(e.stage) .. ", rank " .. tostring(e.rank) .. ", difficulty " .. tostring(e.difficulty) .. ", friends " .. e.friends .. ", together " .. tostring(e.together_s) .. " s")
            if coop8_send_event then coop8_send_event("bdone " .. e.what .. " " .. tostring(e.stage or "-")) end
        end
        if not c.chapter and not c.merc and not c.playing and S.last and coop8_link_read and coop8_badges_link(S, coop8_link_read(), c.t) then log("a friend finished too (heard without a player)") end
        local seen = coop8_badges_match(S)
        if e or seen or now - write_t >= WRITE_EVERY or now < write_t then
            write_t = now
            json.dump_file(FILE, coop8_badges_file(S, c))
        end
    end)
    if not ok and errs < 5 then errs = errs + 1 log("error: " .. tostring(err)) end
end)
log("ready")
