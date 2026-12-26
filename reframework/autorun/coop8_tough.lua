-- coop8_tough.lua: village-coop, how strong the enemies are in co-op, the same in every game (v0.7.0).
-- Two players make the game easier (each does full damage), and its hidden difficulty (app.RankManager: 10 ranks that follow how well one
-- plays) went its own way in each game. So the host's game says both, and everyone's follows ("tough <mode> <players> <point> <whose>").
-- RE8 (disassembled 2026-12-26): app.EnemyCore.calcDamage, which every enemy's own calcDamage calls first, works out what a hit does (with the
-- rank's rate: RankManager's, Shadows of Rose's or The Mercenaries' own) and app.PlayerCore...calcDamage what a hit on the player does. What
-- they give back is all we change: an enemy's health stays the game's own number, so what the games tell each other about it stays true, and
-- the bosses' own code (health held at a form's end) still has the last word.
-- And a friend's hit, already worked out in their game, lands as it was sent: it took this game's rate on top (1.2 of it at an average rank),
-- put right half a second later - a second hit within that time started from the wrong number and the two games stayed apart
-- (bots 2026-12-26, t_tough.py: 10 to 12 points after each pair of hits).
-- Pure: coop8_tough_mode(word), _rates(mode, players) -> give, receive; _hit(what the game worked out, as sent or nil, ours) -> the damage;
--       _take(text) -> mode, players, point or nil, whose rank (story, rose, merc); _players(s, here, now) -> how many play
local GEN = (coop8_tough_gen or 0) + 1
coop8_tough_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_tough] " .. tostring(msg)) end end

-- step: how much more an enemy takes for each friend (0.5: half as much again); hit: what theirs do to us
local MODES = { normal = { step = 0, hit = 1 }, more = { step = 0.5, hit = 1 }, much = { step = 1, hit = 1.25 } }
local GONE_FOR, LOOK_EVERY, SAY_EVERY, POINT_MAX = 30.0, 1.0, 10.0, 20000
function coop8_tough_mode(m) return MODES[m or ""] and m or "normal" end
function coop8_tough_rates(mode, players)
    local m, friends = MODES[coop8_tough_mode(mode)], math.max(0, math.min(3, (players or 1) - 1))
    if friends == 0 then return 1, 1 end
    return 1 / (1 + m.step * friends), m.hit
end
-- (nothing stays nothing: an enemy that can't be hurt now)
function coop8_tough_hit(worked_out, sent, ours)
    if sent and worked_out > 0 then return sent end
    return worked_out * ours
end
function coop8_tough_take(text)
    local m, n, p, whose = tostring(text):match("^tough (%a+) (%d) (%d+) ?(%a*)$")
    if not m then return nil end
    p = tonumber(p)
    return coop8_tough_mode(m), tonumber(n), p <= POINT_MAX and p or nil, whose ~= "" and whose or nil
end
-- (a friend's load looks like leaving: they count until they have been gone for GONE_FOR s)
function coop8_tough_players(s, here, now)
    if not s.n or here >= s.n then s.n, s.t = here, nil return s.n end
    s.t = s.t or now
    if now - s.t >= GONE_FOR then s.n, s.t = here, nil end
    return s.n
end

local old = coop8_tough
coop8_tough = { host = old and old.host or nil, seen = old and old.seen or {}, exact = {}, give = 1, recv = 1, players = 1 }
local T = coop8_tough
-- our own setting (coop8_menu.lua says it); it counts in the host's game
function coop8_tough_set(mode)
    coop8_enemy_strength = coop8_tough_mode(mode)
    T.look_t = nil
end
-- the mode everybody plays with now, and whether it is ours to say
function coop8_tough_now() return T.on or "normal", T.lead ~= false end

-- The friend's damage just put on this controller (addManualDamage) lands as it is. The hit itself is kept, so its place in memory stays its own.
function coop8_tough_exact(dc)
    local info = dc and dc:get_field("ManualDamageInfo")
    if info then T.exact[info:get_address()] = { info = info, dc = dc, t = os.clock() } end
end
local function forget(now)
    for at, x in pairs(T.exact) do
        local cur = now - x.t > 1.0 and (safe(x.dc.get_field, x.dc, "ManualDamageInfo") or 0)
        if cur == 0 or cur and cur ~= 0 and cur:get_address() ~= at then T.exact[at] = nil end
    end
end

-- (Shadows of Rose keeps its own; The Mercenaries' ranks are its stages'. A point is only for the same one there: Rose's was put into a
-- friend's main story, and could have gone into their save; review 2026-12-26)
local function whose()
    if coop8_mercs_stage and coop8_mercs_stage() then return "merc" end
    return coop8_rose_here and coop8_rose_here() and "rose" or "story"
end
local function manager() return sdk.get_managed_singleton(whose() == "rose" and "app.Ch10RankManager" or "app.RankManager") end
if not coop8_tough_hooked then
    coop8_tough_hooked = true
    -- (the Executioner's cores are no enemies of their own: em1600, coop8_cores.lua)
    for _, name in ipairs({ "app.EnemyCore", "app.Em1600.Em1600CoreController" }) do
    local sent
    sdk.hook(sdk.find_type_definition(name):get_method("calcDamage"),
        function(args)
            sent = nil
            local t = coop8_tough
            if t and next(t.exact) and t.exact[sdk.to_int64(args[3])] then sent = sdk.to_float(args[4]) end
        end,
        function(r)
            local s, t = sent, coop8_tough
            sent = nil
            if not t or (t.give == 1 and not s) then return r end
            return sdk.float_to_ptr(coop8_tough_hit(sdk.to_float(r), s, t.give) + 0.0)
        end)
    end
    -- one for each kind of player: Ethan in both views, Rose, The Mercenaries' and Chris (each calls its own base's)
    for _, name in ipairs({ "app.PlayerCoreFPS", "app.PlayerCoreTPS", "app.PlayerCorePl2001", "app.PlayerCorePl4000", "app.PlayerCorePl6000" }) do
        local td = sdk.find_type_definition(name)
        local m = td and td:get_method("calcDamage")
        if m then
            sdk.hook(m, function() end, function(r)
                local t = coop8_tough
                if not t or t.recv == 1 then return r end
                return sdk.float_to_ptr(coop8_tough_hit(sdk.to_float(r), nil, t.recv) + 0.0)
            end)
        else log(name .. ".calcDamage not found") end
    end
end

local function set(mode, players)
    if mode ~= T.on or players ~= T.players then
        log("enemies: " .. mode .. ", " .. players .. (players == 1 and " player" or " players"))
    end
    T.on, T.players = mode, players
    T.give, T.recv = coop8_tough_rates(mode, players)
end
local function word(point) return string.format("tough %s %d %d %s", T.on, T.players, point, whose()) end
local function point() local m = manager() return m and safe(m.call, m, "get_RankPoint") end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_tough_gen ~= GEN then return end
    local mode, players, p, of = coop8_tough_take(text)
    if not mode or coop8_enemies_is_host == nil or coop8_enemies_is_host() then return end
    T.host = { mode = mode, players = players, point = p, whose = of, t = os.clock() }
    T.look_t = nil
end
local function look(now, playing)
    -- (a friend in another chapter fights their own enemies)
    local here = coop8_friends_near and #coop8_friends_near(now) or 0
    local n = coop8_tough_players(T.seen, here + 1, now)
    if n == 1 then T.lead, T.host, T.said = nil, nil, nil return set("normal", 1) end
    if not playing then return end             -- (a session left is noticed at the menu too)
    T.lead = coop8_enemies_is_host == nil or coop8_enemies_is_host()
    if T.lead then
        T.host = nil
        set(coop8_tough_mode(coop8_enemy_strength), n)
        local p = here > 0 and point()
        if not p then return end
        local w = word(p)
        if w ~= T.said or now - (T.said_t or -100) > SAY_EVERY then
            T.said, T.said_t = w, now
            if coop8_send_event then coop8_send_event(w, true) end
        end
    elseif T.host then
        set(T.host.mode, T.host.players)
        local p, want = point(), T.host.point
        if p and want and p ~= want and T.host.whose == whose() then
            local m = manager()
            pcall(m.call, m, "SetPoint(System.Int32, System.Boolean)", want, false)      -- (held to our own difficulty's range by the game)
        end
    end
end
local errs = 0
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_tough_gen ~= GEN then return end
    local now = os.clock()
    if T.look_t and now - T.look_t < LOOK_EVERY and now >= T.look_t then return end
    T.look_t = now
    if next(T.exact) then pcall(forget, now) end
    local ok, err = pcall(look, now, coop8_in_play == nil or coop8_in_play() == true)
    if not ok and errs < 5 then errs = errs + 1 log("error: " .. tostring(err)) end
end)
log("ready")
