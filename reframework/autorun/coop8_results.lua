-- coop8_results.lua: village-coop, who did what in a Mercenaries stage, on the game's own result screen (v0.7.0).
-- The score is the team's (every kill counts for everybody, coop8_mercs.lua), so the "Total Result" said nothing about the players. Each game
-- counts its own player's kills and what the game gave for them, and tells the others ("mtally <run> <character> <kills> <points>": totals,
-- so a line lost or heard twice does no harm). The screen shows them beside the rank, in its own fonts, and under it the team's kills and best combo.
-- RE8 (bots 2026-12-26): MercenariesScoreManager.ScoreDataContainer.execute(request) adds a score; a kill's request names the dead
-- enemies' spawn points, and the total before and after is what they gave. Who killed one: coop8_enemies.lua (coop8_enemy_died).
-- Pure: coop8_results_kill(t, id, ours, now), _gain(t, ids, points, now), _line(text) -> run, character, kills, points,
--       _places(n) -> { x, y } each, _rows(d) -> { name, char, text, points } each
local GEN = (coop8_results_gen or 0) + 1
coop8_results_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_results] " .. tostring(msg)) end end

local TOGETHER = 5.0                       -- s between a kill seen and its points at most (either may be first)
local SAY_GAP, SAY_EVERY = 1.0, 15.0       -- s: a change is told this soon again, and all of it now and then
local LEFT, RIGHT, MID = 492, 1428, 960    -- the result screen's 1920x1080: free either side of the rank
local CHARS = { "Ethan", "Chris", "Heisenberg", "Lady Dimitrescu" }        -- (as in coop8_mercs.lua)

-- t: { kills, points, open = { [spawn point] = { mine = our kill?, points =, t = } } }
local function open_of(t, id, now)
    local o = t.open[id]
    if o and (now - o.t > TOGETHER or now < o.t) then o = nil end
    if not o then o = { t = now } t.open[id] = o end
    return o
end
local function close(t, id, o)
    if o.mine == nil or o.points == nil then return end
    if o.mine then t.points = t.points + o.points end
    o.done, t.open[id] = true, nil
end
function coop8_results_kill(t, id, ours, now)
    local o = open_of(t, id, now)
    local h = t.heard and t.heard[id]
    if h then t.heard[id] = nil end
    o.mine = ours == true and not (h and now >= h and now - h <= TOGETHER)
    if o.mine then
        t.kills = t.kills + 1
        t.counted = t.counted or {}
        t.counted[id] = o
        o.k = now
    end
    close(t, id, o)
end
-- A friend says they killed it too: both games saw it die by themselves (a hazard; two hits at once). One of us has it: ours if
-- our word stands against theirs (coop8_wins_over), else it is taken off again, or not counted when it dies here in a moment.
function coop8_results_heard(t, id, now, stands)
    if stands then return end
    local o = t.counted and t.counted[id]
    if o and now >= o.k and now - o.k <= TOGETHER then
        t.counted[id] = nil
        t.kills = t.kills - 1
        if o.done then t.points = t.points - o.points else o.mine = false end
        return
    end
    t.heard = t.heard or {}
    t.heard[id] = now
end
function coop8_results_gain(t, ids, points, now)
    for _, id in ipairs(ids) do
        local o = open_of(t, id, now)
        o.points = math.floor(points / #ids + 0.5)
        close(t, id, o)
    end
end
function coop8_results_line(text)
    local run, c, k, p = tostring(text):match("^mtally (%d+) (%d) (%d+) (%d+)$")
    if not run or #k > 6 or #p > 9 then return nil end
    c = tonumber(c)
    return run, CHARS[c] and c or nil, tonumber(k), tonumber(p)
end
local ONE, TWO = { 610 }, { 540, 680 }
function coop8_results_places(n)
    local out = {}
    if n < 2 then return out end
    for _, side in ipairs({ { LEFT, n > 3 and TWO or ONE }, { RIGHT, n > 2 and TWO or ONE } }) do
        for _, y in ipairs(side[2]) do out[#out + 1] = { x = side[1], y = y } end
    end
    return out
end
function coop8_results_rows(d)
    local out = {}
    local function row(name, r)
        out[#out + 1] = { name = name, char = r.char or "", text = r.kills .. (r.kills == 1 and " kill" or " kills"), points = r.points .. " points" }
    end
    row("You", d.me)
    table.sort(d.others, function(a, b) return a.k < b.k end)
    for _, o in ipairs(d.others) do if #out < 4 then row(o.name, o) end end
    return out
end

-- In a stage ------------------------------------------------------------------------------------------------------
local prev = coop8_results
coop8_results = prev or { me = { kills = 0, points = 0, open = {} }, others = {} }
local T = coop8_results
-- T.run: the run these are of; T.others[who] = { name, char, kills, points, k, t } (who: the friend's id, they may leave)
local function run_id()
    local r = coop8_mercs and coop8_mercs.run
    return r and tostring(r.id) or nil
end
local function fresh(run)
    T.run, T.me, T.said = run, { kills = 0, points = 0, open = {} }, nil
    -- (a friend's first line may be here before our own restart)
    local keep = {}
    for who, o in pairs(T.others) do if o.run == run then keep[who] = o end end
    T.others = keep
end
function coop8_enemy_died(id, by_friend)
    if coop8_results_gen ~= GEN or not run_id() then return end
    if T.run ~= run_id() then fresh(run_id()) end
    coop8_results_kill(T.me, id, not by_friend, os.clock())
end
local function ids_of(list)
    local at, ids = {}, {}
    for id, l in pairs(coop8_enemies and coop8_enemies.live or {}) do
        local a = l.info and safe(l.info.get_address, l.info)
        if a then at[a] = id end
    end
    for i = 0, (safe(list.call, list, "get_Count") or 0) - 1 do
        local e = safe(list.call, list, "get_Item", i)
        local c = e and safe(e.get_field, e, "<comboParam>k__BackingField")
        local s = c and safe(c.get_field, c, "<spawnInfo>k__BackingField")
        ids[#ids + 1] = s and at[s:get_address()] or "?" .. i
    end
    return ids
end
if not coop8_results_hooked then
    local td = sdk.find_type_definition("app.MercenariesScoreManager.ScoreDataContainer")
    local m = td and td:get_method("execute")
    if m then
        coop8_results_hooked = true
        local box, before, list
        sdk.hook(m, function(args)
            box = nil
            pcall(function()
                local o = sdk.to_managed_object(args[3]):get_field("<option>k__BackingField")
                if not o or o:get_type_definition():get_name() ~= "DefeatedScoreRequestOption" then return end
                list = o:call("get_deadEnemies")
                local b = sdk.to_managed_object(args[2])
                before = b:call("get_totalScore")
                box = list and b or nil
            end)
        end, function(r)
            if box then
                local ok, err = pcall(function() coop8_results_on_gain(list, box:call("get_totalScore") - before) end)
                if not ok then log("error at a score: " .. tostring(err)) end
                box, list = nil, nil
            end
            return r
        end)
    end
end
function coop8_results_on_gain(list, points)
    if not run_id() then return end
    if T.run ~= run_id() then fresh(run_id()) end
    coop8_results_gain(T.me, ids_of(list), points, os.clock())
end
local function word()
    local _, i = coop8_mercs_playing_char()
    return string.format("mtally %s %d %d %d", T.run, i or 0, T.me.kills, T.me.points)
end
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "mtally") end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_results_gen ~= GEN then return end
    local dead = text:match("^ekill (%S+)$")
    if dead then
        if run_id() and T.run == run_id() then coop8_results_heard(T.me, dead, os.clock(), coop8_wins_over ~= nil and coop8_wins_over(from or 1) == true) end
        return
    end
    if text:sub(1, 7) ~= "mtally " then return end
    local run, c, kills, points = coop8_results_line(text)
    if not run then return end
    local k = from or 1
    local who = coop8_slot_ids and coop8_slot_ids[k] or k
    T.others[who] = { run = run, name = coop8_friend_full_name and coop8_friend_full_name(k) or "Your friend", char = CHARS[c], kills = kills, points = points, k = k }
end
local function tell(now)
    local run = run_id()
    if not run or run == "own" then return end
    if T.run ~= run then fresh(run) end
    if now - (T.said_t or -100) < SAY_GAP and now >= (T.said_t or 0) then return end
    local w = word()
    if w == T.said and now - T.said_t < SAY_EVERY then return end
    T.said, T.said_t = w, now
    if coop8_send_event then coop8_send_event(w, true) end
end

-- On the result screen ----------------------------------------------------------------------------------------------
local U = nil                              -- what we added: { main = its address, all, rows, team }
local look_t, tried = -100, nil
local function screen()
    local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = s and safe(s.call, s, "findComponents(System.Type)", sdk.typeof("app.GUIRogueClearResult"))
    for _, d in ipairs(arr and coop8_elements(arr) or {}) do
        local go = safe(d.call, d, "get_GameObject")
        if go and safe(go.call, go, "get_DrawSelf") == true then return safe(d.get_field, d, "<mainPanel>k__BackingField") end
    end
    return nil
end
local function build(main, n)
    local kit = coop8_ui_kit
    local lay = kit.child(main, "c_layout")
    local rank = kit.child(lay, "c_rank")
    local title = kit.child(rank, "m_title")
    if not title then return nil, "the screen's panels not found" end
    local B = { used = {}, made = {}, all = {}, style = kit.style_of(title) }
    B.by, B.order = kit.donors(main)
    local u, why = { main = main:get_address(), lay = lay, rank = rank, all = B.all, made = B.made, rows = {} }, nil
    local INK, RED = 0xFF141719, 0xFF282884               -- (the screen's own ink, and the red of its rank)
    local function text(o)
        local t, w = kit.text(B, lay, o)
        why = why or w
        return t
    end
    for i, p in ipairs(coop8_results_places(n)) do
        local function line(dy, fs, slot, col) return text({ x = p.x, y = p.y + dy, w = 330, h = fs + 12, fs = fs, slot = slot, col = col, align = "c" }) end
        u.rows[i] = { name = line(-44, 32, 9, INK), char = line(-14, 22, 7, INK), text = line(18, 26, 9, RED), points = line(46, 24, 7, INK) }
    end
    u.team = text({ x = MID, y = 796, w = 900, h = 36, fs = 24, slot = 7, col = INK, align = "c" })
    if why then
        for _, e in ipairs(B.made) do pcall(e.call, e, "remove") end
        kit.keep(B.all)
        return nil, why
    end
    -- (a new one goes in front of its panel's list: drawn first, under the paper, without this; bots 2026-12-26)
    for _, e in ipairs(B.made) do pcall(e.call, e, "set_Priority", 1) end
    return u
end
local function off(main)
    if not U then return end
    if main and U.main == main:get_address() then for _, e in ipairs(U.made) do pcall(e.call, e, "remove") end end
    if coop8_ui_kit then coop8_ui_kit.keep(U.all) end        -- (let go of a moment later: coop8_lobbyui.lua)
    U = nil
end
function coop8_results_model()
    local d = { me = { kills = T.me.kills, points = T.me.points, char = (coop8_mercs_playing_char()) }, others = {} }
    local kills = T.me.kills
    for _, o in pairs(T.others) do if o.run == T.run then d.others[#d.others + 1] = o kills = kills + o.kills end end
    local combo = coop8_mercs_mgr("ComboManager")
    combo = combo and tonumber(safe(combo.call, combo, "get_stageComboCountMax"))
    return coop8_results_rows(d), "Killed together: " .. kills .. (combo and combo > 0 and "     Best combo: " .. combo or "")
end
local function show(now)
    local flow_end = T.run and T.run ~= "own" and T.run == run_id() and next(T.others) ~= nil and coop8_mercs_at_result()
    if not flow_end then if U then off(safe(screen)) end return end
    local main = screen()
    if not main or not coop8_ui_kit then if U then off(nil) end return end
    local rows, team = coop8_results_model()
    if #rows < 2 then return end
    if U and (U.main ~= main:get_address() or #U.rows ~= #rows) then off(main) end
    if not U then
        if tried == main:get_address() then return end        -- (it couldn't be made there: not again and again)
        local u, why = build(main, #rows)
        if not u then tried = main:get_address() log("not on the result screen: " .. tostring(why)) return end
        U = u
        log("on the result screen: " .. #rows .. " players")
    end
    -- (the scores are counted up first, then the rank comes, and we with it)
    local on = safe(U.rank.call, U.rank, "get_Visible") == true
    if on ~= U.on then U.on = on for _, e in ipairs(U.made) do pcall(e.call, e, "set_Visible", on) end end
    for i, r in ipairs(rows) do
        local e = U.rows[i]
        coop8_ui_kit.say(e.name, coop8_ui_kit.clean(r.name, 14)) coop8_ui_kit.say(e.char, r.char)
        coop8_ui_kit.say(e.text, r.text) coop8_ui_kit.say(e.points, r.points)
    end
    coop8_ui_kit.say(U.team, team)
end
-- (tests) what is on the screen now
function coop8_results_shown()
    if not U then return nil end
    local o = {}
    for _, e in ipairs(U.rows) do o[#o + 1] = e.name.msg .. " | " .. e.char.msg .. " | " .. e.text.msg .. " | " .. e.points.msg end
    return { rows = o, team = U.team.msg, on = U.on, over = safe(U.team.t.call, U.team.t, "get_Priority") }
end
local errs = 0
re.on_frame(function()
    if coop8_results_gen ~= GEN then return end
    if not run_id() and not U then return end
    local now = os.clock()
    if now - look_t < 0.2 and now >= look_t then return end
    look_t = now
    local ok, err = pcall(function() tell(now) show(now) end)
    if not ok and errs < 5 then errs = errs + 1 log("error: " .. tostring(err)) end
end)
pcall(re.on_script_reset, function() if coop8_results_gen == GEN and U then pcall(function() off(screen()) end) end end)
log("ready")
