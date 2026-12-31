-- coop8_mercs.lua: village-coop, The Mercenaries (Winters' Expansion's version) as one shared run (2026-12-22, owner: "Build it";
-- docs/superpowers/specs/2026-12-22-mercenaries-design.md).
--
-- The host opens the mode - the lobby's "Start the stage" (What to play: The Mercenaries) or the game's own way - and picks a stage and a character. The
-- load the game then asks for (MercenariesGameFlowManager.requestLoad) is sent as
--   lobbystart merc s<stage index> <stamp> <anyway>
-- A guest's game opens the mode and shows the game's own character screen for that stage; the player picks.
-- Without the expansion (the game's own answer, app.DLCManager) nobody is taken along.
-- In a stage the games stay together by these lines ("merc <word> <run> <floor> [<value>]"; run: the start's stamp, a line of
-- another run is ignored):
--   coming / in / out     a player on the way, in the stage (again every BEAT s), gone from it
--   exit                  at the shop's exit: the next area starts once everybody is there
--   goal <seconds left>   an area finished: everybody finishes it, with the same time left (the score counts it)
--   clock <seconds left>  the host's clock, every CLOCK_EVERY s while fighting
--   over                  the host's time is up
--   orb <place>           a time orb hit: everybody's own copy of it goes, and gives its seconds in each game
--   restart <new run> / quit <save> / home    the host's Restart and Quit; home: back at the main menu
-- Enemies are shared by coop8_enemies.lua as anywhere: a kill gives everybody its score and its seconds in their own game.
-- RE8 facts (bots, 2026-12-22): MercenariesStageController._StageFlow 17 the shop, 1 fighting, 7 a result screen, 14 time up;
-- requestTransitionArea is the one way on from both; TimeController.AdjustTimeSec moves a running clock.

local GEN = (coop8_mercs_gen or 0) + 1
coop8_mercs_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_mercs] " .. tostring(msg)) end end
local function say(text) if coop8_join_say then coop8_join_say(text, true) end log(text) end

local BOOT = "DLCRoot_GE/DLC05/DLC05_1/MercenariesPlusGE"
local STAGES = 12
local FLOW_SHOP, FLOW_FIGHT, FLOW_RESULT, FLOW_TIMEUP, FLOW_END = 17, 1, 7, 14, 12
local END_BUSY = { [5] = true, [6] = true, [7] = true, [9] = true, [14] = true, [23] = true, [24] = true }
local END_WAIT, LOAD_WAIT = 20.0, 60.0  -- s
local MENU_SETTLE = 1.5            -- s the mode's menu has to be there before we act in it
local MENU_FOR, STUCK = 90, 25     -- s the mode's menu may take to come / a stage that never started loading
local BEAT, GONE_FOR = 5.0, 20.0   -- s between a player's own lines / of silence: gone (a load sends on)
local CLOCK_EVERY, CLOCK_MIN = 2.0, 0.25
local HELD_FOR = 8.0                   -- s: a guest's own time doesn't run out while the host was heard this lately

coop8_mercs = coop8_mercs or { peers = {} }
local M = coop8_mercs
-- M.go: the start we follow { phase, host, stage, id, t }; M.run: the run we're in { id, stage, host, exit, floor }; M.peers[k]:
-- friend k in it { state = "coming" | "in" | "ended" (their stage is over, ours isn't) | nil, floor, exit, t }

-- Pure parts ------------------------------------------------------------------------------------------------------
local function stage_of(i)
    i = math.tointeger(tonumber(i))
    return i and i >= 0 and i < STAGES and i or nil
end
function coop8_mercs_field(stage) return stage_of(stage) and "s" .. stage_of(stage) or "-" end
function coop8_mercs_params(field) return { merc = true, stage = stage_of(tostring(field or ""):match("^s(%d+)$")) } end
-- the session's words, as its host's lobby writes them (coop8_chapter_label)
function coop8_mercs_playing(chapter) return chapter == "The Mercenaries" end
-- The stages and characters (bot B 2026-12-22, in the mode's own menu), and what this player has unlocked of them. At the main menu
-- the mode's save isn't loaded, so what its menu showed is remembered (KNOWN_FILE; the game's save is only read): nil until the
-- mode was open once. hash: the character's id in the mode's settings and save, in the order of the save's list.
local STAGE_NAMES = { [0] = "The Village", "The Castle", "The Factory", "The Mad Village", "The Bloody Village", "The Bloody River",
    "The Village II", "The Castle II", "The Factory II", "The Mad Village II", "The Bloody Village II", "The Bloody River II" }
local CHARS = { { key = "ethan", name = "Ethan", hash = 1895327011, look = "ethan" }, { key = "chris", name = "Chris", hash = 1175121680, look = "chris_gear" },
    { key = "heisenberg", name = "Heisenberg", hash = 2565128367, look = "heisenberg" },
    { key = "dimitrescu", name = "Lady Dimitrescu", hash = 3338808926, look = "dimitrescu" } }
local KNOWN_FILE = "coop8_mercs.json"
function coop8_mercs_stage_name(i) return STAGE_NAMES[math.tointeger(tonumber(i))] end
-- "1100" <-> { true, true, false, false } (from: the first index)
function coop8_mercs_bits(list, from, to)
    local out = {}
    for i = from, to do out[#out + 1] = list[i] == true and "1" or "0" end
    return table.concat(out)
end
function coop8_mercs_unbits(text, from, n)
    if type(text) ~= "string" or #text ~= n or text:find("[^01]") then return nil end
    local out = {}
    for i = 1, n do out[from + i - 1] = text:sub(i, i) == "1" end
    return out
end
function coop8_mercs_known()
    if coop8_mercs_known_fake ~= nil then return coop8_mercs_known_fake or nil end
    return M.known
end
-- the stage picked, or the first open one if it isn't open (any more); as given while the unlocks aren't known
function coop8_mercs_open_stage(i)
    local K = coop8_mercs_known()
    if not K or K.stages[i] then return STAGE_NAMES[i] and i or 0 end
    for s = 0, STAGES - 1 do if K.stages[s] then return s end end
    return 0
end
function coop8_mercs_chars()
    local K, out = coop8_mercs_known(), {}
    for i, c in ipairs(CHARS) do out[i] = { key = c.key, name = c.name, open = K ~= nil and K.chars[i] == true } end
    return out
end
local function char_now()
    local K, first = coop8_mercs_known(), nil
    for i, c in ipairs(CHARS) do
        if K and K.chars[i] then
            if c.key == M.char then return c end
            first = first or c
        end
    end
    return first or CHARS[1]
end
function coop8_mercs_char() return char_now().key end
function coop8_mercs_char_name() return char_now().name end
function coop8_mercs_char_look() return char_now().look end
-- A guest's next step. c: at ("main", "mode": the mode's own menu, nil: neither), owned, stage (nil: the host is in one already),
-- chars (how many characters this player has unlocked), picked (theirs was picked in the lobby, and is open)
function coop8_mercs_way(c)
    if not c.owned then return "not owned" end
    if c.at == "main" then return "open" end
    if c.at ~= "mode" then return "wait" end
    if not c.stage then return "next" end
    return (c.chars or 0) > 1 and not c.picked and "pick" or "start"
end
-- The game wants to leave the place it is in. c: flow, party (somebody else is in the run), mine (the mod's own call)
-- -> "game" (as the game does it), "hold" (the shop: wait for the others), "goal" (tell the others, and go)
function coop8_mercs_leave(c)
    if c.mine or not c.party then return "game" end
    if c.flow == FLOW_SHOP then return "hold" end
    return c.flow == FLOW_FIGHT and "goal" or "game"
end
-- between the end of the fight and the stage's result: our game is still counting and saving. Pure.
function coop8_mercs_end_busy(flow) return END_BUSY[flow] == true end
-- Is everybody at this shop's exit? A friend who quit (no state) or is gone isn't waited for.
function coop8_mercs_all_at_exit(me, friends)
    if not me.exit then return false end
    for _, f in pairs(friends) do
        if f.state and f.state ~= "ended" and not f.gone and not (f.state == "in" and f.floor == me.floor and f.exit == me.floor) then return false end
    end
    return true
end
-- What to add to our clock to have the host's; nil: nothing
-- One of the game's menus (an ability to choose, the pause menu) stops that game's clock; with a friend in the run it goes on.
-- s: { left, t } as last returned; left: the clock now. -> the new s, seconds to take off. Pure.
function coop8_mercs_clock_still(s, left, now)
    if not s or math.abs(left - s.left) > 0.01 or now < s.t or now - s.t > 1.0 then return { left = left, t = now }, 0 end
    local dt = now - s.t
    if dt < 0.25 then return s, 0 end
    return { left = left - dt, t = now }, dt
end
function coop8_mercs_clock_fix(mine, theirs)
    if not mine or not theirs or mine <= 0 or theirs <= 0 then return nil end
    local d = theirs - mine
    return math.abs(d) >= CLOCK_MIN and d or nil
end
-- A place as one whole number, to half a metre (2 km each way, 500 m up and down); nil: off the map
function coop8_mercs_spot(x, y, z)
    local a, b, c = math.floor(x * 2 + 0.5) + 4096, math.floor(y * 2 + 0.5) + 1024, math.floor(z * 2 + 0.5) + 4096
    if a < 0 or a > 8191 or b < 0 or b > 2047 or c < 0 or c > 8191 then return nil end
    return (a << 24) | (b << 13) | c
end
function coop8_mercs_spot_pos(n)
    n = math.tointeger(n)
    if not n or n < 0 then return nil end
    return ((n >> 24) - 4096) / 2, (((n >> 13) & 2047) - 1024) / 2, ((n & 8191) - 4096) / 2
end
function coop8_mercs_line(text)
    local word, run, floor, value = tostring(text):match("^merc (%l+) (%w+) (%d+) ?([%d%.]*)$")
    if not word then return nil end
    return { word = word, run = run, floor = math.tointeger(tonumber(floor)), value = tonumber(value) }
end

-- The game's side --------------------------------------------------------------------------------------------------
local getters, fields = {}, {}
local function mgr(name)                       -- the mode's managers, asked anew each time (they go with the stage)
    local m = getters[name]
    if m == nil then
        local td = sdk.find_type_definition("app.MercenariesUtility")
        m = td and td:get_method("get_Cache" .. name) or false
        getters[name] = m
    end
    local o = m and safe(m.call, m, nil) or nil
    if o and coop8_alive and not coop8_alive(o) then return nil end
    return o
end
local function fld(o, name)
    if not o then return nil end
    local td = o:get_type_definition()
    local key = td:get_full_name() .. "." .. name
    local f = fields[key]
    if f == nil then
        local t = td
        f = false
        while t and not f do
            f = t:get_field(name) or t:get_field("<" .. name .. ">k__BackingField") or false
            t = t:get_parent_type()
        end
        fields[key] = f
    end
    return f and safe(f.get_data, f, o), f
end
local function num(o, name) local v = fld(o, name) return tonumber(v) end
local function put(o, name, v)
    local _, f = fld(o, name)
    return f and pcall(o.set_field, o, f:get_name(), v) == true
end
local function flow_manager() return mgr("GameFlowManager") end
local function stage_controller() return mgr("MercenariesStageController") end
local function stage_flow() return num(stage_controller(), "_StageFlow") end
local function floor_now() return math.tointeger(num(stage_controller(), "FloorNumber")) end
local function clock() local t = mgr("TimeController") return t and tonumber(safe(t.call, t, "get_remainTimeSec")), t end
local function in_play() return coop8_in_play ~= nil and coop8_in_play() == true end
local function session_state() return coop8_session and coop8_session().state or "none" end
local function hosting() return session_state() == "hosting" end
coop8_mercs_mgr, coop8_mercs_fld = mgr, fld          -- (for the tests)

function coop8_mercs_open_menu()
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return stm ~= nil and pcall(stm.call, stm, "requestBonusContentJump", BOOT) == true
end
-- The lobby's "Start the stage": the mode opens and goes into this stage as our character (host_step). stage nil (the unlocks
-- aren't known): its own menu, to pick both there.
function coop8_mercs_start(stage)
    if not (coop8_rose_owned and coop8_rose_owned()) or not coop8_mercs_open_menu() then return false end
    M.host = stage and { stage = stage, char = coop8_mercs_char(), t = os.clock() } or nil
    log(stage and ("starting " .. tostring(STAGE_NAMES[stage]) .. " as " .. M.host.char) or "to the mode's menu")
    return true
end
local function save_known()
    local K = M.known
    pcall(json.dump_file, KNOWN_FILE, { chars = K and coop8_mercs_bits(K.chars, 1, #CHARS) or nil,
        stages = K and coop8_mercs_bits(K.stages, 0, STAGES - 1) or nil, char = M.char })
end
if not M.read then
    M.read = true
    local raw = safe(fs.read, KNOWN_FILE)
    local t = raw and raw:find("{") and safe(json.load_file, KNOWN_FILE)
    if type(t) == "table" then
        local chars, stages = coop8_mercs_unbits(t.chars, 1, #CHARS), coop8_mercs_unbits(t.stages, 0, STAGES)
        if chars and stages then M.known = { chars = chars, stages = stages } end
        for _, c in ipairs(CHARS) do if c.key == t.char then M.char = c.key end end
    end
end
-- -> false: not unlocked
function coop8_mercs_set_char(key)
    for _, c in ipairs(coop8_mercs_chars()) do
        if c.key == key and c.open then
            M.char = key
            if coop8_mercs_known_fake == nil then save_known() end
            return true
        end
    end
    return false
end
-- what the mode's save says now (nil: not loaded): { chars, stages }
local function unlocked()
    return safe(function()
        local U = sdk.find_type_definition("app.MercenariesSaveDataUtility")
        if U:get_method("canAccessSaveData"):call(nil) ~= true then return nil end
        local list = U:get_field("SaveDataContainer"):get_data(nil):get_field("SaveData"):get_field("GEGeneralData"):get_field("AvailableCharacter")
        local defs = flow_manager():get_field("stageNameDefinition"):get_field("StageData")
        local K = { chars = {}, stages = {} }
        if list:call("get_Count") < #CHARS or defs:call("get_Count") < STAGES then return nil end
        for i = 1, #CHARS do K.chars[i] = list:call("get_Item", i - 1) == true end
        for i = 0, STAGES - 1 do K.stages[i] = U:get_method("isAvailableStage"):call(nil, defs:call("get_Item", i):get_field("StageIDHash")) == true end
        return (K.chars[1] or K.chars[2]) and K or nil
    end)
end
coop8_mercs_unlocked = unlocked                       -- (for the tests)
local function learn(now)
    if M.learn_t and now - M.learn_t < 3 and now >= M.learn_t then return end
    M.learn_t = now
    local K = unlocked()
    if not K then return end
    local old = M.known
    if old and coop8_mercs_bits(old.chars, 1, #CHARS) == coop8_mercs_bits(K.chars, 1, #CHARS)
        and coop8_mercs_bits(old.stages, 0, STAGES - 1) == coop8_mercs_bits(K.stages, 0, STAGES - 1) then return end
    M.known = K
    save_known()
    log("unlocked: characters " .. coop8_mercs_bits(K.chars, 1, #CHARS) .. ", stages " .. coop8_mercs_bits(K.stages, 0, STAGES - 1))
end
-- the character we play as now: name, number in the list
function coop8_mercs_playing_char()
    local hash = fld(mgr("CharacterSettings"), "PlayerID")
    for i, c in ipairs(CHARS) do if c.hash == hash then return c.name, i end end
    return nil
end
function coop8_mercs_at_result() return stage_flow() == FLOW_END end
-- the character the next load takes (the mode's own character screen sets the same): only an open one -> set?
local function be(key)
    local K = unlocked()
    for i, c in ipairs(CHARS) do
        if c.key == key and K and K.chars[i] then
            local s = mgr("CharacterSettings")
            if not s then return false end
            put(s, "PlayerID", c.hash)
            safe(function() sdk.find_type_definition("app.MercenariesSaveDataUtility"):get_method("setLastPlayer"):call(nil, c.hash) end)
            return fld(s, "PlayerID") == c.hash
        end
    end
    return false
end

-- Lines -----------------------------------------------------------------------------------------------------------
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "merc") end
local function send(word, floor, value, quiet, id)
    local R = M.run or M.go
    id = id or R and R.id
    if not id or id == "own" or not coop8_send_event then return end
    coop8_send_event("merc " .. word .. " " .. id .. " " .. (floor or 0) .. (value and " " .. value or ""), quiet)
end
local function friends(now)
    now = now or os.clock()
    for _, p in pairs(M.peers) do p.gone = now - (p.t or now) > GONE_FOR end
    return M.peers
end
local function party(now)
    if not M.run or M.run.id == "own" then return false end
    for _, p in pairs(friends(now)) do if p.state and not p.gone then return true end end
    return false
end
coop8_mercs_party = party
-- Is friend k playing in our run (their body can come and get us up)? Do we share a world with them: outside the mode always.
function coop8_mercs_fights(k)
    local p = M.run and M.run.id ~= "own" and friends()[k]
    return p ~= nil and p ~= false and p.state == "in" and not p.gone
end
function coop8_mercs_one_world(k)
    if not coop8_mercs_here() then return true end
    local p = M.run and M.run.id ~= "own" and M.peers[k]
    return p ~= nil and p ~= false and (p.state == "in" or p.state == "ended")
end
local WORLD = {}
for w in ("espawn ebody edone ekill ehp ehd ehn edown estab efinal epart eundo eaggro crate cage fsm fsmsync wpick useslot slotend prog keydoor gsuccess gshelf gbroken drawer door doorunlock ipick wbomb wblast"):gmatch("%S+") do WORLD[w] = true end
function coop8_mercs_drops(k, text) return WORLD[text:match("^%S+") or ""] == true and not coop8_mercs_one_world(k) end
if coop8_slot_drops then coop8_slot_drops.mercs = function(k) M.peers[k] = nil end end
local function waited_for()                  -- whom we wait for at the exit
    local names = {}
    for k, p in pairs(friends()) do
        if p.state and p.state ~= "ended" and not p.gone and not (p.state == "in" and p.floor == M.run.floor and p.exit == M.run.floor) then
            names[#names + 1] = coop8_friend_name and coop8_friend_name(k) or "your friend"
        end
    end
    return table.concat(names, ", ")
end

-- the mod's own call of one of the mode's functions: our hooks let it through
local function mine(f, ...)
    M.mine = true
    local ok, r = pcall(f, ...)
    M.mine = false
    if not ok then log("call error: " .. tostring(r)) end
    return ok, r
end
local function leave_place()
    local c = stage_controller()
    if not c then return false end
    return (mine(c.call, c, "requestTransitionArea"))
end
-- Time orbs (app.TimeAdditionItem): hit, one runs down (onInteract, then onBreak and its seconds). Every game has its own copy.
local ORB_NEAR = 1.0                   -- m
local function place(o)
    return safe(function() local p = o:call("get_GameObject"):call("get_Transform"):call("get_Position") return { p.x, p.y, p.z } end)
end
local function on_orb(o)                 -- -> true: the game's own hit isn't let through
    if M.mine or not M.run or not party() then return end
    -- (a friend's hit came first and the orb is still breaking: a second one starts it over, and its seconds came twice, bots 2026-12-23)
    if o and safe(o.call, o, "get_isInteracted") == true then return true end
    local p = o and place(o)
    local spot = p and coop8_mercs_spot(p[1], p[2], p[3])
    if spot then send("orb", floor_now() or 0, string.format("%d", spot)) end
end
local function take_orb(spot)
    local x, y, z = coop8_mercs_spot_pos(spot)
    if not x then return end
    local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local best, least = nil, ORB_NEAR
    for _, o in ipairs(coop8_elements(s:call("findComponents(System.Type)", sdk.typeof("app.TimeAdditionItem"))) or {}) do
        local p = place(o)
        local d = p and math.sqrt((p[1] - x) ^ 2 + (p[2] - y) ^ 2 + (p[3] - z) ^ 2)
        if d and d < least then best, least = o, d end
    end
    if not best then log("a friend's time orb isn't here") return end
    if safe(best.call, best, "get_isInteracted") == true or safe(best.call, best, "get_isFinish") == true then return end      -- (we hit it too)
    -- (far from our player the game has the orb switched off, and it would never run down: its last step at once)
    local off = safe(best.call, best, "get_isExecuteCulling") == true
    mine(best.call, best, "onInteract")
    if off then mine(best.call, best, "onBreak") end
end
-- The clock at the goal, to the middle of a hundredth: the score counts hundredths, and a rounding apart was 5 points apart. Pure.
function coop8_mercs_goal_left(left) return math.floor((left or 0) * 100) / 100 + 0.005 end
-- the area is finished: as the game's own goal does it, its two calls (the first stops the clock)
local function finish_area(left)
    local t, tc = clock()
    local d = left and t and left - t
    if d and math.abs(d) < 60 then put(tc, "AdjustTimeSec", (num(tc, "AdjustTimeSec") or 0) + d) end      -- (the same time left: the same score)
    local g = mgr("GoalManager")
    if g then mine(g.call, g, "onInteractedGoal") end
    return leave_place()
end
local function flow_call(name)
    local g = flow_manager()
    return g ~= nil and (mine(g.call, g, name))
end

-- the stage restarted or left as the game's own menus do it: they tell every part of the mode first (the score, the clock), then ask
-- the game's flow (asked straight away, 2026-12-22: the old score stayed, and one game hung on the next area's load). From the pause
-- menu they save, on the result screen that is done already.
local function stage_call(name)
    local c = stage_controller()
    if not c then return false end
    if stage_flow() == FLOW_END then return (mine(c.call, c, name, false, nil)) end
    local normal = safe(function() return sdk.find_type_definition("app.MercenariesSavePattern"):get_field("Normal"):get_data(nil) end)
    return (mine(c.call, c, name, true, normal))
end

-- The stage's hooks ----------------------------------------------------------------------------------------------
local function begin_run(id, stage)
    M.run = { id = id, stage = stage, t = os.clock() }
    if coop8_revive_fresh then coop8_revive_fresh() end
    if coop8_enemies_new_run then coop8_enemies_new_run(true) end
    log("run " .. id .. ", stage " .. tostring(stage))
end
local function on_load(stage)
    if M.go and M.go.stage == stage and session_state() == "joined" then
        begin_run(M.go.id, stage)
        M.go, M.peers = nil, { { state = "coming", t = os.clock() } }         -- (the host: on their way, or there already)
        if coop8_lobby_guest_phase then coop8_lobby_guest_phase(nil) end
        send("coming")
        return
    end
    M.go, M.host, M.peers = nil, nil, {}
    local id = hosting() and coop8_lobby_send_start and coop8_lobby_send_start("merc", nil, coop8_mercs_field(stage)) or nil
    begin_run(id or "own", stage)
end
-- -> true: the game's call is dropped
local function on_leave()
    if M.mine or not M.run then return false end
    local flow, floor = stage_flow(), floor_now()
    -- (we are leaving the shop already: the game counts every call, and a second one skipped an area)
    local since = M.run.left_t and os.clock() - M.run.left_t
    if since and since >= 0 and since < 3 then return true end
    local what = coop8_mercs_leave({ flow = flow, party = party(), mine = M.mine })
    if what == "goal" then
        local t, tc = clock()
        local left = coop8_mercs_goal_left(t)
        if t and t > 0 then put(tc, "AdjustTimeSec", (num(tc, "AdjustTimeSec") or 0) + left - t) end
        send("goal", floor, string.format("%.3f", left))
    elseif what == "hold" then
        if M.run.exit ~= floor then
            M.run.exit, M.run.floor = floor, floor
            send("exit", floor)
            M.said_t = os.clock()
            if not coop8_mercs_all_at_exit({ floor = floor, exit = true }, friends()) then say("Waiting for " .. waited_for() .. " at the exit") end
        end
        return true
    end
    return false
end
local function on_restart(save)
    if M.mine or not M.run or M.run.id == "own" then return false end
    if not hosting() then
        if M.run.last and M.run.last.going then return false end      -- (the host's restart, by our own result screen)
        if not party() or session_state() ~= "joined" then                -- (alone by now: a run of our own)
            begin_run("own", M.run.stage)
            M.peers = {}
            return false
        end
        local host = M.peers[1]
        say(M.run.ended and host and host.state == "in" and "Your run is over: wait for the host, or pick Quit" or "The host restarts the stage for everyone")
        M.run.asked = M.run.ended                                          -- (the result screen closes with it: see stage_step)
        return true
    end
    local new = string.format("%d%03d", os.time(), math.random(0, 999))
    send("restart", 0, new)
    begin_run(new, M.run.stage)
    for _, p in pairs(M.peers) do p.floor, p.exit = nil, nil if p.state then p.state = "coming" end end
    return false
end
local function on_quit(save)
    if M.mine or not M.run then return false end
    if hosting() then send("quit", 0, save and "1" or "0") else send("out") end
    M.last, M.run, M.peers = M.run.id, nil, {}
    return false
end
local function on_home()
    if hosting() and M.last and coop8_send_event and not M.mine then coop8_send_event("merc home " .. M.last .. " 0") end
end
coop8_mercs_on = { load = on_load, leave = on_leave, restart = on_restart, quit = on_quit, home = on_home, orb = on_orb }     -- (the hooks go by this: a reload)
-- (only in the expansion's mode: the base game's older one may use the same functions)
for key, f in pairs(coop8_mercs_on) do coop8_mercs_on[key] = function(a) if coop8_mercs_here() then return f(a) end return false end end
if not coop8_mercs_hooked then
    coop8_mercs_hooked = true
    local function hook(tname, name, key, arg)
        local td = sdk.find_type_definition(tname)
        local m = td and td:get_method(name)
        if not m then log("no " .. tname .. "." .. name) return end
        sdk.hook(m, function(args)
            local a = arg and sdk.to_int64(args[3]) & arg
            if arg == 1 then a = a == 1 end
            local ok, skip = pcall(coop8_mercs_on[key], a)
            if not ok then log(name .. " error: " .. tostring(skip)) return end
            if skip == true then return sdk.PreHookResult.SKIP_ORIGINAL end
        end, function(r) return r end)
    end
    hook("app.MercenariesGameFlowManager", "requestLoad", "load", 0xffffffff)
    hook("app.MercenariesStageController", "onRestertStage", "restart", 1)
    hook("app.MercenariesStageController", "onQuitTitle", "quit", 1)
    hook("app.MercenariesGameFlowManager", "ReturnMainMenu", "home")
    hook("app.MercenariesStageController", "requestTransitionArea", "leave")
end
if not coop8_mercs_hooked_orb then
    coop8_mercs_hooked_orb = true
    local td = sdk.find_type_definition("app.TimeAdditionItem")
    local m = td and td:get_method("onInteract")
    if m then
        sdk.hook(m, function(args)
            local ok, skip = pcall(coop8_mercs_on.orb, sdk.to_managed_object(args[2]))
            if not ok then log("orb error: " .. tostring(skip)) elseif skip then return sdk.PreHookResult.SKIP_ORIGINAL end
        end, function(r) return r end)
    end
end

-- The friends' lines ----------------------------------------------------------------------------------------------
-- (coop8_lobby.lua hands them over at the mode's menu, coop8_ghost.lua again in play: every one of them may come twice)
function coop8_mercs_on_event(text, from)
    if coop8_mercs_gen ~= GEN then return end
    local l = coop8_mercs_line(text)
    if not l then return end
    from = from or 1
    local host_said = from == 1 and session_state() == "joined"
    if l.word == "home" then
        if host_said then M.home = l.run end                               -- (done at the mode's menu: go_home)
        return
    end
    if host_said and (l.word == "restart" and l.value or l.word == "quit") and coop8_lobby_merc_change then
        coop8_lobby_merc_change(l.run, l.word == "restart" and string.format("%d", l.value) or nil)
    end
    if M.go and l.run == M.go.id and host_said and l.word == "restart" and l.value then M.go.id = string.format("%d", l.value) return end
    if M.go and l.run == M.go.id and host_said and l.word == "quit" then M.go.gone = true return end
    local R = M.run
    -- (the host went on again before we followed their last restart)
    local last = R and host_said and R.last
    if last and last.id and l.run == last.id then
        if l.word == "restart" and l.value then last.id = string.format("%d", l.value)
        elseif l.word == "quit" then R.last = { what = "quit", t = os.clock() } end
        return
    end
    if not R or l.run ~= R.id then return end
    if last and last.going and l.word == "restart" and l.value then R.id = string.format("%d", l.value) return end
    local p = M.peers[from] or {}
    M.peers[from] = p
    p.t = os.clock()
    if l.word == "coming" then
        p.state = "coming"
        R.beat_t = nil                                                    -- (they hear where we are before they are in play)
    elseif l.word == "ended" then p.state = "ended"
    elseif l.word == "in" then p.state, p.floor = "in", l.floor
    elseif l.word == "exit" then p.state, p.floor, p.exit = "in", l.floor, l.floor
    elseif l.word == "out" then p.state, p.floor, p.exit = nil, nil, nil
    elseif l.word == "goal" then
        p.state, p.floor = "in", l.floor
        R.goal = { floor = l.floor, left = l.value }
    elseif l.word == "clock" and host_said then
        R.theirs = { floor = l.floor, left = l.value, t = p.t }
    elseif l.word == "orb" and l.value then
        if l.floor == floor_now() then R.orbs = R.orbs or {} R.orbs[#R.orbs + 1] = l.value end
    elseif l.word == "over" and host_said then R.over = l.floor
    elseif l.word == "restart" and host_said and l.value then
        say("The host restarts the stage")
        R.last = { what = "restart", id = string.format("%d", l.value), from = from, t = p.t }
    elseif l.word == "quit" and host_said then
        say("The host left the stage")
        R.last = { what = "quit", t = p.t }
    end
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_mercs_gen == GEN and text:sub(1, 5) == "merc " then coop8_mercs_on_event(text, from) end
end

-- In a stage ------------------------------------------------------------------------------------------------------
local function menu_open()
    local gm = sdk.get_managed_singleton("app.GUIManager")
    return gm ~= nil and (tonumber(safe(gm.get_field, gm, "exclusiveArrayLastIndex")) or 0) > 0
end
local function clock_step(R, now, floor)
    local still, sc = clock()
    if still and still > 0 and party(now) and menu_open() then            -- (only then: the goal stops it too)
        local take
        R.still, take = coop8_mercs_clock_still(R.still, still, now)
        if take > 0 then put(sc, "AdjustTimeSec", (num(sc, "AdjustTimeSec") or 0) - take) end
    else R.still = nil end
    if hosting() then
        R.fought = floor
        if now - (R.clock_t or -100) >= CLOCK_EVERY then
            R.clock_t = now
            local left = clock()
            if left and left > 0 then send("clock", floor, string.format("%.2f", left), true) end
        end
        return
    end
    local host = M.peers[1]
    local with_host = host and host.state == "in" and not host.gone and host.floor == floor
    local mine_left, mc = clock()
    if mine_left and mine_left > 0 then
        -- the host's time is up: ours too. Not before theirs: a kill's seconds may still be on their way here.
        if R.over == floor then
            R.over = nil
            log("the host's time is up")
            put(mc, "AdjustTimeSec", (num(mc, "AdjustTimeSec") or 0) - mine_left)
            return
        elseif with_host and mine_left < 1.0 and now - (host.t or 0) < HELD_FOR then
            put(mc, "AdjustTimeSec", (num(mc, "AdjustTimeSec") or 0) + 1.0)
        end
    end
    local h = R.theirs
    if not h then return end
    R.theirs = nil
    if h.floor ~= floor then R.fix = nil return end
    local left, tc = clock()
    -- (the seconds a kill gives reach the two games a moment apart: only a difference seen twice is one)
    local d = coop8_mercs_clock_fix(left, h.left)
    if d and R.fix and math.abs(d - R.fix) < 1.0 then
        put(tc, "AdjustTimeSec", (num(tc, "AdjustTimeSec") or 0) + d)
        if math.abs(d) >= 1 then log(string.format("the clock: %+.2f s, to the host's", d)) end
        R.fix = nil
    else R.fix = d end
end
local function gui(tname)
    return safe(function()
        local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        local arr = s:call("findComponents(System.Type)", sdk.typeof(tname))
        return arr and coop8_elements(arr)[1] or nil
    end)
end
-- A screen of the mode closed as the game closes it when its own next one opens (without it the title's or the stage list's picture
-- stayed over the stage; pressing the title from here took a hook on every input the game asks for, and one such bot crashed)
local function hide_screen(tname)
    local d = gui(tname)
    local go = d and safe(d.call, d, "get_GameObject")
    if not go or safe(go.call, go, "get_DrawSelf") ~= true then return end
    safe(function() d:call("get_order"):call("hide", false, true, true, nil) end)
end
-- What the player had open in the run that ends (Duke's shop, an ability to choose): closed, or it lies over the next run
local OPEN_SCREENS = { "app.GUIRogueRewardDialog", "app.GUIRogueFloorResult", "app.GUIShopMenu", "app.GUIShop", "app.GUIRemainMoney", "app.GUIShopBg", "app.GUIPauseMenu" }
local function close_screens() for _, t in ipairs(OPEN_SCREENS) do hide_screen(t) end end
-- The host restarted or left: we too, once our own end of the stage is through (it saves the record; coop8_mercs_end_busy).
-- On the stage's result screen by its own Restart / Quit: it shows what this player unlocked, and closes (left open behind the next
-- load, it kept the controls: the loading screen's "Continue" could never be pressed, bots 2026-12-22).
local function follow_end(R, now)
    local e = R.last
    local flow = stage_flow()
    if now < e.t then e.t = now end
    if e.going then                                  -- the screen is on its way (its messages wait for the player)
        if flow ~= FLOW_END then R.last = nil end
        return
    end
    if coop8_mercs_end_busy(flow) and now - e.t < END_WAIT then
        if flow == FLOW_RESULT and now - (e.next_t or -100) > 2 then          -- (the area's result waits for a press)
            e.next_t = now
            local d = gui("app.GUIRogueFloorResult")
            if d then pcall(d.call, d, "onNext") end
        end
        return
    end
    local screen = nil
    if flow == FLOW_END then
        local d = gui("app.GUIRogueClearResult")
        local go = d and safe(d.call, d, "get_GameObject")
        if go and safe(go.call, go, "get_DrawSelf") == true then
            e.seen_t = e.seen_t or now
            if now - e.seen_t < 1.0 then return end                            -- (still opening)
            screen = d
        elseif not R.asked and now - e.t < END_WAIT then return end        -- (asked: our own press closed it already)
    elseif not in_play() and now - e.t < LOAD_WAIT then return end             -- (our own load first)
    if e.what == "restart" then
        begin_run(e.id, R.stage)
        -- (the others are on their way too: what they said of the last run would pull us out of the first shop)
        for k, p in pairs(M.peers) do M.peers[k] = p.state and { state = "coming", t = now } or nil end
        M.peers[e.from] = { state = "in", floor = 0, t = now }
        M.run.last = screen and { what = "restart", going = true, t = now } or nil
        if screen then pcall(screen.call, screen, "onRestart") else close_screens() stage_call("onRestertStage") end
    elseif screen then
        e.going = true
        pcall(screen.call, screen, "onQuit")
    else
        M.last, M.run, M.peers = R.id, nil, {}
        close_screens()
        stage_call("onQuitTitle")
    end
end
-- Our own lines, also while a load is on (its "Continue" waits for the player; review 2026-12-22: silent, a slow one was left behind)
local function beat(R, now)
    if R.id == "own" or now - (R.beat_t or -100) < BEAT and now >= (R.beat_t or -100) then return end
    R.beat_t = now
    local e = R.last
    if e and e.id then send("coming", 0, nil, true, e.id)
    elseif e and not e.going then return
    elseif e or not R.floor then send("coming", 0, nil, true)
    elseif R.ended then send("ended", R.floor, nil, true)
    else send(R.exit == R.floor and "exit" or "in", R.floor, nil, true) end
end
local function go_home(now)
    if not M.home or M.run or M.go or not coop8_mercs_menu() then M.home_t = nil return end
    if M.home ~= M.last then M.home = nil return end
    M.home_t = M.home_t or now
    if now - M.home_t < MENU_SETTLE and now >= M.home_t then return end
    local over = coop8_lobby_screens_over and coop8_lobby_screens_over()
    if over ~= false then return end                                      -- (what they unlocked is being shown)
    M.home, M.last, M.home_t = nil, nil, nil
    flow_call("ReturnMainMenu")
end
local function stage_step(now)
    local R = M.run
    if not R then M.run, R = { id = "own", t = now }, nil return end
    if R.id == "own" then return end
    local flow, floor = stage_flow(), floor_now()
    if not flow or not floor then return end
    if not R.here_t or now < R.here_t then
        -- (what was noted while the last run's world still stood)
        if not R.here_t and floor == 0 and coop8_enemies_new_run then coop8_enemies_new_run(false) end
        R.here_t = now
    end
    local ended = flow == FLOW_END
    if R.floor ~= floor or ended and not R.ended then
        if R.floor ~= floor then R.orbs = nil R.exit, R.theirs, R.fix, R.clock_t = nil, nil, nil, nil end
        R.floor, R.ended, R.beat_t = floor, ended, nil
        beat(R, now)
    end
    if ended and R.asked and (not party(now) or session_state() ~= "joined") then
        log("nobody to restart it for us any more: our own")
        begin_run("own", R.stage)
        M.peers = {}
        stage_call("onRestertStage")
        return
    end
    if now - (R.go_t or -100) < 3 and now >= (R.go_t or 0) then return end          -- (a change just asked for)
    if flow ~= FLOW_FIGHT then
        if coop8_revive_raise then coop8_revive_raise("The area is over") end
        if hosting() and R.fought == floor and (flow == FLOW_TIMEUP or flow == FLOW_RESULT) then
            R.fought = nil
            if flow == FLOW_TIMEUP or fld(stage_controller(), "IsGameOver") == true then send("over", floor) end
        end
    end
    if flow == FLOW_SHOP then
        local ahead = false
        for _, p in pairs(friends(now)) do ahead = ahead or p.state == "in" and not p.gone and (p.floor or 0) > floor end
        -- (in the first shop a friend may not have been heard yet)
        local heard = floor > 0 or now - R.here_t > BEAT + 1
        if ahead or heard and coop8_mercs_all_at_exit({ floor = floor, exit = R.exit == floor }, friends(now)) then
            log("to the next area (" .. (ahead and "a friend is there" or "everybody at the exit") .. ")")
            R.go_t, R.left_t = now, os.clock()
            leave_place()
        end
    elseif flow == FLOW_FIGHT then
        if R.goal and R.goal.floor == floor then
            local left = R.goal.left
            R.goal, R.go_t = nil, now
            log("a friend finished the area")
            if coop8_revive_raise then coop8_revive_raise("Your friend finished the area") end
            finish_area(left)
            return
        end
        while R.orbs and R.orbs[1] do take_orb(table.remove(R.orbs, 1)) end
        -- (time is up, and the game waits for the menu we are in: the others would wait with it)
        local left = clock()
        if left and left <= 0 and party(now) and now - (R.shut_t or -100) > 1 then
            R.shut_t = now
            close_screens()
        end
        clock_step(R, now, floor)
    end
end

-- Following the host -----------------------------------------------------------------------------------------------
local function done(why)
    if why then log(why) end
    M.go = nil
    if coop8_lobby_guest_phase then coop8_lobby_guest_phase(nil) end
end
local function characters()
    return safe(function() return sdk.find_type_definition("app.MercenariesSaveDataUtility"):get_method("availableCharacterCount"):call(nil) end) or 1
end
-- the game's own character screen, for the host's stage (the stage need not be unlocked here: we only come along)
local function open_characters(G)
    local gm = sdk.get_managed_singleton("app.GUIManager")
    local hash = sdk.find_type_definition("app.GUIName"):get_field("RogueCharacterSelectHash"):get_data(nil)
    local h = gm:call("createGUI(System.UInt32, System.Boolean)", hash, false)
    G.handle = h and h:add_ref() or nil
    G.made_t = os.clock()
end
local function show_characters(G)
    local d = fld(G.handle, "driver")
    if not d then return false end
    hide_screen("app.GUIRogueTitle")
    hide_screen("app.GUIRogueMainMenuGE")
    local P = sdk.find_type_definition("app.GUIRogueCharacterSelect.Parameter"):create_instance():add_ref()
    put(P, "selectStage", G.stage)
    G.param = P                                 -- (kept: the screen reads it a frame later)
    d:call("get_order"):call("openCharacterSelect(app.GUIRogueCharacterSelect.Parameter)", P)
    return true
end
-- Who we follow as: picked in this mode's lobby, no character screen. In the mode already (their next stage): nil, its own screen
-- asks, so that a player can change character between stages.
function coop8_mercs_follow_char(here)
    if here or not coop8_mercs_known() or not coop8_lobby_game or coop8_lobby_game().kind ~= "merc" then return nil end
    return coop8_mercs_char()
end
-- coop8_lobby.lua: the host started, or plays, The Mercenaries, and we follow. params: coop8_mercs_params, with .id
function coop8_mercs_follow(host, params)
    local owned = coop8_rose_owned ~= nil and coop8_rose_owned() == true
    if not owned then
        say(host .. " is playing The Mercenaries. You need the Winters' Expansion to join.")
        return
    end
    if M.go then                                       -- (the host is at another stage by now)
        log("another start: this one instead")
        if M.go.phase == "pick" or M.go.phase == "make" then hide_screen("app.GUIRogueCharacterSelect") end
    end
    M.home = nil
    M.go = { phase = "open", host = host, stage = params.stage, id = params.id, char = coop8_mercs_follow_char(coop8_mercs_here()), t = os.clock() }
    if coop8_lobby_guest_phase then coop8_lobby_guest_phase("merc", host) end
    say(host .. (params.stage and " started The Mercenaries: joining" or " is playing The Mercenaries: you join their next stage"))
    -- (in the mode already: from its menu, or out of the stage we are in, see the frame below)
    if not coop8_mercs_here() and not coop8_mercs_open_menu() then done("the mode didn't open") say("Couldn't open The Mercenaries") end
end
local function load_stage(stage)
    hide_screen("app.GUIRogueTitle")
    hide_screen("app.GUIRogueMainMenuGE")
    local g = flow_manager()
    pcall(g.call, g, "requestLoad", stage)
    pcall(g.call, g, "StartMercenaries")
end
-- one of the game's boxes ("Save successful." the first time) or a load is over the mode's menu
local function menu_busy()
    return (coop8_lobby_screens_over and coop8_lobby_screens_over()) ~= false or coop8_lobby_loading ~= nil and coop8_lobby_loading() == true
end
-- The host's own start from the lobby (coop8_mercs_start): in the mode's menu, straight on into the stage. What isn't open after all
-- is picked on the game's own screens. It waits for this one visit to the menu only: backed out of it, in a game, or something
-- else picked in the lobby, it is dropped (it went off at a later visit, or said "Couldn't open" in the story: review 2026-12-22).
function coop8_mercs_drop_start(why)
    if not M.host then return end
    M.host = nil
    log("no start: " .. why)
end
local MENU_GONE = 1.5               -- s without the mode's menu, once it was up: the player left it
local LOAD_FOR = 25                 -- s for the stage to come after we asked for it
local function host_step(now)
    local H = M.host
    if not H then return end
    if now < H.t then H.t = now end
    if not hosting() then return coop8_mercs_drop_start("the session is over") end
    if in_play() then return coop8_mercs_drop_start("in a game") end
    if H.load_t then
        if now - H.load_t > LOAD_FOR then coop8_mercs_drop_start("the stage didn't load") say("The stage didn't start: pick it here") end
        return
    end
    if not coop8_mercs_menu() then
        H.menu_t = nil
        if H.seen then
            H.gone_t = H.gone_t or now
            if now - H.gone_t > MENU_GONE then coop8_mercs_drop_start("the mode's menu was left") end
            return
        end
        if now - H.t > MENU_FOR then M.host = nil say("Couldn't open The Mercenaries") end
        return
    end
    H.menu_t, H.seen, H.gone_t = H.menu_t or now, true, nil
    if now - H.menu_t < MENU_SETTLE then return end
    if menu_busy() then H.t = now return end
    local K = unlocked()
    if not K then
        if now - H.menu_t > MENU_FOR then M.host = nil say("Pick your stage here") end
        return
    end
    if not K.stages[H.stage] or not be(H.char) then M.host = nil say("That isn't unlocked here: pick your stage and character") return end
    H.load_t = now
    load_stage(H.stage)
end
coop8_mercs_host_step = host_step                -- (bot tests)
local function follow_step(now)
    local G = M.go
    if not G then return end
    if now < G.t then G.t = now end
    if session_state() ~= "joined" then done("no longer in the session") return end
    if G.gone then done("the host left the stage") say(G.host .. " left the stage: you join their next one") return end
    if G.seen and in_play() then done("into the game") return end
    if G.id and now - (G.beat_t or -100) >= BEAT then G.beat_t = now send("coming", 0, nil, true) end
    local menu = coop8_mercs_menu()
    if not menu then
        G.menu_t = nil
        if now - G.t > MENU_FOR then done("the mode's menu never came") say("Couldn't open The Mercenaries") end
        return
    end
    G.menu_t, G.seen = G.menu_t or now, true
    if now - G.menu_t < MENU_SETTLE then return end
    if G.phase == "open" then
        if menu_busy() then G.t = now return end
        local way = coop8_mercs_way({ at = "mode", owned = true, stage = G.stage, chars = characters(), picked = G.stage ~= nil and G.char ~= nil and be(G.char) })
        if way == "next" then done("waiting for the host's next stage")
        elseif way == "start" then
            G.phase, G.t = "load", now
            load_stage(G.stage)
        else
            G.phase = "make"
            open_characters(G)
        end
    elseif G.phase == "make" then
        if now - G.made_t < 1.0 then return end
        if show_characters(G) then
            G.phase, G.t = "pick", now
            say("Pick your character to join " .. G.host)
        elseif now - G.made_t > 10 then done("no character screen") say("Couldn't show the characters: pick a stage yourself, or go back") end
    elseif G.phase == "pick" then
        if now - G.t < 2.0 then return end
        -- (Back: the game hides it and shows its stage list)
        local d = safe(fld, G.handle, "driver")
        local go = d and (not coop8_alive or coop8_alive(d)) and safe(d.call, d, "get_GameObject")
        if not go or safe(go.call, go, "get_DrawSelf") ~= true then
            send("out")
            local host = G.host
            done("left the character screen")
            say("You stay here: you can join " .. host .. "'s next stage")
        end
    elseif G.phase == "load" and now - G.t > STUCK then
        done("still at the mode's menu")
        say("Couldn't start the stage")
    end
end

local step_t = -100
re.on_frame(function()
    if coop8_mercs_gen ~= GEN then return end
    local now = os.clock()
    if now - step_t < 0.1 and now >= step_t then return end
    step_t = now
    if not coop8_mercs_here() then
        if M.run then
            if M.run.id ~= "own" then send("out") end
            M.last, M.run, M.peers = M.run.id, nil, {}
        end
        M.home = nil
        if not M.go and not M.host then return end
    end
    local ok, err = pcall(function()
        local stage = coop8_mercs_stage()
        if stage or coop8_mercs_menu() then learn(now) end
        if M.host and not M.go and not stage then host_step(now) return end
        if M.go and stage and M.go.phase ~= "load" then
            -- the host started a stage while we are in one (our own, or their last one's end): out of it first, as our own Quit does it
            local G = M.go
            G.t = now
            if session_state() ~= "joined" or G.gone then follow_step(now) return end
            if G.id and now - (G.beat_t or -100) >= BEAT then G.beat_t = now send("coming", 0, nil, true, G.id) end
            M.run = M.run or { id = "own", t = now }
            if not M.run.last or M.run.last.what ~= "quit" then M.run.last = { what = "quit", t = now } end
            follow_end(M.run, now)
            return
        end
        if M.run then beat(M.run, now) end
        if M.go then follow_step(now)
        elseif M.run and M.run.last and stage then follow_end(M.run, now)
        elseif stage and in_play() then stage_step(now)
        else go_home(now) end
    end)
    if not ok and err ~= M.err then M.err = err log("step error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
