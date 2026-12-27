-- coop8_vote.lua: village-coop, skipping a cutscene by vote (v0.7.0). The host's setting "Skip cutscenes": Anyone (as always: one player's
-- skip skips for all) or Everyone agrees. With the vote, pressing Skip is a yes; the scene is skipped once everybody watching it said yes
-- (the last one's game skips and tells the others "skip", coop8_story.lua). Who isn't watching, or left, doesn't hold it up.
-- Between the games: "skiprule <anyone|all>" from the host, "skipvote <in|yes|out> [scene]" from everyone (in: a cutscene runs here).
-- RE8 (disassembled 2026-12-26): the cutscene menu's onEventSkip calls EventSystemApp.requestEventSkip and marks itself isEnterSkip, and
-- a menu so marked doesn't bring back what it hid when it closes: the mark is taken off again when the skip only was a vote.
-- A yes is for the scenes running where it was said ("skipvote yes c21e210_00"): the next one, right behind it, needs its own.
-- Pure: coop8_vote_rule(word), _take(text) -> in / yes / out or nil, its scene or nil, _takes_skip(rule, running), _count(v, here, now) -> have, need, _text(have, need, name, ours)
local GEN = (coop8_vote_gen or 0) + 1
coop8_vote_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_vote] " .. tostring(msg)) end end

local STARTING = 5.0                       -- s: a scene here may be about to start in a friend's game too
local OVER_FOR = 1.0                       -- s without a cutscene: over (one scene may follow another)
local LOOK_EVERY, SAY_EVERY = 0.2, 10.0
function coop8_vote_rule(w) return w == "all" and "all" or "anyone" end
function coop8_vote_take(text)
    local w, at = tostring(text):match("^skipvote (%a+) ?([%w_]*)$")
    if w ~= "in" and w ~= "yes" and w ~= "out" then return nil end
    return w, at ~= "" and #at <= 40 and at or nil
end
-- (everyone agreed to the scene that runs here: a "skip" that finds none isn't kept for the next)
function coop8_vote_takes_skip(rule, running) return rule ~= "all" or running == true end
-- v: { since = when the scene started here, mine = our yes, theirs = { [friend] = their last word }, at = { [friend] = its scene }, scenes = { [name] = true } running here }; here: the friends linked now
function coop8_vote_count(v, here, now)
    local have, need = v.mine and 1 or 0, 1
    local starting = now >= v.since and now - v.since < STARTING
    for _, k in ipairs(here) do
        local w = v.theirs[k]
        if w == "in" or w == "yes" or starting then need = need + 1 end
        local at = v.at and v.at[k]
        if w == "yes" and (not at or not v.scenes or v.scenes[at]) then have = have + 1 end
    end
    return have, need
end
function coop8_vote_text(have, need, name, ours)
    local n = " (" .. have .. " of " .. need .. ")"
    if not name then return "You voted to skip" .. n end
    if ours then return name .. " wants to skip too" .. n end
    return name .. " wants to skip" .. n .. ". Press Skip to agree."
end

local old = coop8_vote
coop8_vote = { theirs = old and old.theirs or {}, at = old and old.at or {}, mine = false, since = nil, host = old and old.host or nil }
local V = coop8_vote
-- V.since: when the cutscene running here started; nil: none; V.host: the host's rule as heard
local function is_host() return coop8_enemies_is_host == nil or coop8_enemies_is_host() == true end
function coop8_vote_rule_now()
    if coop8_split_one_screen and coop8_split_one_screen() then return "anyone" end      -- (split screen: both see player 1's picture then, and only player 1 is heard)
    if is_host() then return coop8_vote_rule(coop8_skip_rule) end
    return coop8_vote_rule(V.host)
end
-- (a friend not heard for a moment still counts: a vote must not pass because of a hiccup)
local HERE_FOR, here_t = 4.0, {}
local function here(now)
    -- (one in another chapter watches their own story: not asked, not counted)
    for _, f in ipairs(coop8_friends_here and coop8_friends_here(now) or {}) do
        if not (coop8_friend_apart and coop8_friend_apart(f.k)) then here_t[f.k] = now else here_t[f.k] = nil end
    end
    local out = {}
    for k = 1, 3 do if here_t[k] and now >= here_t[k] and now - here_t[k] < HERE_FOR then out[#out + 1] = k end end
    return out
end
local function send(w) if coop8_send_event then coop8_send_event(w, true) end end
local function say(text) if coop8_join_say then pcall(coop8_join_say, text, true) end end
local function scenes_now()
    local set, first = {}, nil
    for _, name in ipairs(coop8_running_scene_names and coop8_running_scene_names() or {}) do
        local s = not name:find(" (not started)", 1, true) and name:gsub("[^%w_]", ""):sub(1, 40) or ""
        if s ~= "" then set[s] = true first = first or s end
    end
    return first and set or nil, first
end
local function word(w) return "skipvote " .. w .. (w ~= "out" and V.scene and " " .. V.scene or "") end
local function cleared()
    V.mine = false
    for k, w in pairs(V.theirs) do if w == "yes" then V.theirs[k] = "in" end end
end
-- Skip was pressed here (coop8_story.lua, before the game does it): true = only a vote so far, not to be skipped yet
function coop8_vote_press(now)
    if coop8_vote_gen ~= GEN or coop8_vote_rule_now() ~= "all" then return false end
    local friends = here(now)
    if #friends == 0 then return false end
    if not V.since then V.since = now V.scenes, V.scene = scenes_now() end
    local first = not V.mine
    V.mine = true
    local have, need = coop8_vote_count(V, friends, now)
    if have >= need then cleared() return false end
    if first then V.said, V.said_t = word("yes"), now send(V.said) end
    say(coop8_vote_text(have, need))
    log("voted to skip: " .. have .. " of " .. need)
    V.unmark = true
    return true
end
-- the scene is being skipped (here, or by a friend's "skip"): what follows needs its own votes
function coop8_vote_skipped() if coop8_vote_gen == GEN then cleared() end end
if not coop8_vote_hooked then
    local td = sdk.find_type_definition("app.GUIEventPauseMenu")
    local m = td and td:get_method("onEventSkip")
    if m then
        coop8_vote_hooked = true
        local menu
        sdk.hook(m, function(args) menu = coop8_vote and sdk.to_managed_object(args[2]) or nil if coop8_vote then coop8_vote.unmark = nil end end, function(r)
            if menu and coop8_vote.unmark then pcall(menu.call, menu, "set_isEnterSkip", false) end
            menu = nil
            return r
        end)
    end
end

if coop8_ev_words then coop8_ev_words(coop8_ev_any, "skipvote") coop8_ev_words(coop8_ev_host, "skiprule") end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_vote_gen ~= GEN then return end
    local rule = text:match("^skiprule (%a+)$")
    if rule then if not is_host() then V.host = coop8_vote_rule(rule) end return end
    local w, at = coop8_vote_take(text)
    if not w then return end
    local k = from or 1
    local new = w == "yes" and (V.theirs[k] ~= "yes" or V.at[k] ~= at)
    V.theirs[k], V.at[k] = w, at
    if new and V.since then
        local have, need = coop8_vote_count(V, here(os.clock()), os.clock())
        if have < need then say(coop8_vote_text(have, need, coop8_friend_full_name and coop8_friend_full_name(k) or "Your friend", V.mine)) end
    end
end
if coop8_slot_drops then coop8_slot_drops.vote = function(k) V.theirs[k], V.at[k], here_t[k] = nil, nil, nil end end

local seen_t
local function look(now)
    local friends = here(now)
    if #friends == 0 then V.since, V.mine, V.said, V.rule_said = nil, false, nil, nil return end
    if is_host() then
        local r = coop8_vote_rule(coop8_skip_rule) .. " " .. #friends
        if r ~= V.rule_said or now - (V.rule_t or -100) > SAY_EVERY then
            V.rule_said, V.rule_t = r, now
            send("skiprule " .. coop8_vote_rule(coop8_skip_rule))
        end
    end
    if coop8_cutscene_running and coop8_cutscene_running(now) then
        seen_t = now
        local set, first = scenes_now()
        if not V.since or (V.scene and set and not set[V.scene]) then V.since, V.mine, V.scene = now, false, first end
        V.scenes, V.scene = set, V.scene or first
    elseif V.since and (not seen_t or now - seen_t > OVER_FOR or now < seen_t) then V.since, V.mine, V.scenes, V.scene = nil, false, nil, nil end
    local w = word(V.since and (V.mine and "yes" or "in") or "out")
    if w ~= V.said or now - (V.said_t or -100) > SAY_EVERY then
        -- (nothing to tell while nobody votes and no scene runs)
        if coop8_vote_rule_now() == "all" then V.said, V.said_t = w, now send(w) end
    end
    if V.since and V.mine then
        local have, need = coop8_vote_count(V, friends, now)
        if (have >= need or coop8_vote_rule_now() ~= "all") and coop8_skip_scene and coop8_skip_scene("everyone agreed") then cleared() end
    end
end
local errs, look_t = 0, -100
re.on_frame(function()
    if coop8_vote_gen ~= GEN then return end
    local now = os.clock()
    if now - look_t < LOOK_EVERY and now >= look_t then return end
    look_t = now
    local ok, err = pcall(look, now)
    if not ok and errs < 5 then errs = errs + 1 log("error: " .. tostring(err)) end
end)
log("ready")
