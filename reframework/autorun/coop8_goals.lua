-- coop8_goals.lua: village-coop, the on-screen goal ("objective") shared between the two games.
-- RE8 facts (NOTES.md, 2026-11-27): app.ObjectiveManager.getEnableObjectives() lists the goals shown now
-- (app.ObjectiveData: ObjectiveID, MessageID = System.Guid). Each goal also exists as an app.Objective component
-- (objects "Objective_Objective_chp25_010"...) with addObjective() / removeObjective() and the same MessageID.
-- ObjectiveManager.unregisterObjective(ObjectiveData) takes a goal away; findObjective(Guid) threw from Lua.
-- Found in a two-bot walk of Chapter2_5: one game kept the chapter's old goal while the other had none (the second
-- game followed the story by jumps and missed the step that cleared it).
-- Shared here: when the set of goals shown changes in one game, the other shows the same set: goals the friend
-- doesn't have are taken away, goals the friend has are added through their app.Objective (once it is loaded).
-- Event (coop8_ghost.lua's reliable channel):
--   goals <seq> <key>,<key>...   or   goals <seq> -      key = the goal's MessageID as d1:d2:d3:d4
--   seq grows with every change (starts at the wall clock, so it keeps growing across a reload); a message older
--   than the last one applied is ignored (an old "goal added" arrived again after the newer "goals -" in a test).
-- SAFETY RULE as everywhere: everything is read from the scene again on every look.

local GEN = (coop8_goals_gen or 0) + 1
coop8_goals_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_goals] " .. tostring(msg)) end end

local POLL_EVERY = 1.0
local APPLY_GUARD = 3.0      -- s: a change we made on the friend's word isn't sent back
local PENDING_FOR = 120      -- s the friend's set waits for its goals to load here

coop8_goals = { sent = 0, applied = 0, last = nil, want = nil, seq = os.time() * 100, friend_seq = coop8_goals and coop8_goals.friend_seq or -1 }
local G = coop8_goals

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end

local function key(g)
    if not g then return nil end
    local a, b, c, d = safe(g.get_field, g, "mData1"), safe(g.get_field, g, "mData2"), safe(g.get_field, g, "mData3"), safe(g.get_field, g, "mData4L")
    if not a then return nil end
    return tostring(a) .. ":" .. tostring(b) .. ":" .. tostring(c) .. ":" .. tostring(d)
end

-- goals shown now: key -> ObjectiveData
local function shown()
    local om = sdk.get_managed_singleton("app.ObjectiveManager")
    local en = om and safe(om.call, om, "getEnableObjectives")
    local out = {}
    if not en then return nil, om end      -- (unreadable - a load - is not "no goals": audit 2026-12-18)
    for i = 0, (safe(en.call, en, "get_Count") or 0) - 1 do
        local d = safe(en.call, en, "get_Item", i)
        local k = d and key(safe(d.get_field, d, "MessageID"))
        if k then out[k] = d end
    end
    return out, om
end

local function as_text(set)
    local ks = {}
    for k in pairs(set) do ks[#ks + 1] = k end
    table.sort(ks)
    return #ks > 0 and table.concat(ks, ",") or "-"
end

-- Make this game show the friend's set. Returns true when done. Goals the friend doesn't have are taken away
-- only on the first try (`remove`): a retry (waiting for the friend's goal to load here) must not take away a goal
-- this game's own story has added since.
local function apply(want, remove)
    local have, om = shown()
    if not om or not have then return false end
    local done = true
    for k, d in pairs(have) do
        if remove and not want[k] then
            if pcall(om.call, om, "unregisterObjective", d) then G.applied = G.applied + 1 log("goal " .. k .. " taken away (the friend doesn't have it)") end
        end
    end
    local missing = {}
    for k in pairs(want) do if not have[k] then missing[k] = true end end
    if next(missing) then
        for _, c in ipairs(find_all("app.Objective") or {}) do
            local k = key(safe(c.get_field, c, "MessageID"))
            if k and missing[k] then
                if pcall(c.call, c, "addObjective()") then
                    missing[k] = nil G.applied = G.applied + 1
                    log("goal " .. k .. " added (" .. tostring(safe(function() return c:call("get_GameObject"):call("get_Name") end)) .. ")")
                end
            end
        end
        if next(missing) then done = false end
    end
    G.applied_t = os.clock()
    return done
end

-- Host and guest (2026-11-28, owner: "the joined guest follows the current host's objectives"). coop8_join.lua says
-- which this game is. The HOST's goals are the session's: the guest shows them, never sends its own, and when its
-- own story changes them anyway (it walks into a trigger first) they are put back to the host's set within
-- FOLLOW_EVERY s. The host ignores the guest's goals. No roles (alone, or the first seconds together): both ways.
local FOLLOW_EVERY = 5
local function role() return coop8_join_role and coop8_join_role() or nil end
local function following()
    -- (review 2026-11-29) a joiner behind / ahead plays its own chapter: coop8_join.lua says when to follow
    if coop8_join_following then return coop8_join_following() == true end
    local r = role() return r == "guest" or r == "joiner"
end
coop8_goals_following = following
coop8_goals_shown = shown          -- (dev test t_goals_rules)
-- What to do with the friend's goals line: "host" (we lead: not taken), "old", "keep" (a joiner behind / ahead plays
-- its own chapter: stored, shown once it follows - audit 2026-12-18, they replaced its own) or "apply". Pure.
function coop8_goals_take(r, follows, seq, friend_seq)
    if r == "host" then return "host" end
    if seq <= friend_seq then return "old" end
    if r == "joiner" and not follows then return "keep" end
    return "apply"
end

local last_poll = -100
re.on_frame(function()
    if coop8_goals_gen ~= GEN then return end
    local now = os.clock()
    if now - last_poll < POLL_EVERY then return end
    last_poll = now
    pcall(function()
        if G.want then
            local first = not G.want.tried
            G.want.tried = true
            if apply(G.want.set, first) or now - G.want.t > PENDING_FOR then G.want = nil end
        end
        local have = shown()
        if not have then return end
        local text = as_text(have)
        -- a guest without the host's set yet asks for it (every 10 s until it comes)
        if following() and not G.host_set and now - (G.ask_t or -100) > 10 and coop8_friend_pos and coop8_friend_pos(now) then
            G.ask_t = now
            pcall(coop8_send_event, "goalsask")
            log("asked the host for its goals")
        end
        -- the guest's goals drifted from the host's: back to the host's (taking away the guest's own)
        if following() and G.host_set and not G.want and text ~= as_text(G.host_set)
            and not (G.applied_t and now - G.applied_t < APPLY_GUARD) and now - (G.follow_t or -100) > FOLLOW_EVERY then
            G.follow_t = now
            G.want = { set = G.host_set, t = now }
            log("goals here (" .. text .. ") differ from the host's (" .. as_text(G.host_set) .. "): following the host")
        end
        if text ~= G.last then
            local first = G.last == nil
            G.last = text
            local ours = not (G.applied_t and now - G.applied_t < APPLY_GUARD)
            if following() then ours = false end         -- a guest never sends its goals
            if not first and ours and coop8_send_event then
                G.seq = G.seq + 1
                coop8_send_event("goals " .. G.seq .. " " .. text) G.sent = G.sent + 1
                log("goals now " .. text .. ", told the friend")
            end
        end
    end)
end)

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_goals_gen ~= GEN then return nil end
    if following() then return nil end                   -- a guest's goals are the host's
    local have = shown()
    if not have then return nil end
    G.seq = G.seq + 1
    return { "goals " .. G.seq .. " " .. as_text(have) }
end

coop8_event_handlers = coop8_event_handlers or {}
if coop8_ev_words then coop8_ev_words(coop8_ev_host, "goalsask") end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_goals_gen ~= GEN then return end
    if text == "goalsask" then                           -- a new guest wants the host's goals now
        local have = not following() and shown() or nil
        if have and coop8_send_event then
            G.seq = G.seq + 1
            local line = "goals " .. G.seq .. " " .. as_text(have)
            coop8_send_event(coop8_to and coop8_to(from, line) or line)
            log("the guest asked for our goals: sent")
        end
        return
    end
    -- the friend's hello: their numbering may start again (a new friend, or their game restarted with a clock behind
    -- the last one's: every goals line of theirs was "old", audit 2026-12-18)
    if text:match("^hello") then if (from or 1) == 1 then G.friend_seq = -1 end return end
    local seq, list = text:match("^goals (%d+) (%S+)$")
    if not list then return end
    seq = tonumber(seq)
    local act = coop8_goals_take(role(), following(), seq, G.friend_seq)
    if act == "host" then log("the guest's goals (" .. list .. ") not taken: the host leads") return end
    if act == "old" then log("old goals message " .. seq .. " ignored") return end
    G.friend_seq = seq
    local set = {}
    if list ~= "-" then for k in list:gmatch("[^,]+") do set[k] = true end end
    G.host_set = set                                     -- the friend's (host's, when we follow) latest set
    if act == "keep" then log("the host's goals kept for later: this joiner plays its own chapter") return end
    G.want = { set = set, t = os.clock() }
end

log("loaded (generation " .. GEN .. ")")
