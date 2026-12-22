-- t_world_forget.lua (bot test, full review 2026-12-21): what props, doors and items keep of a world goes with it.
-- Kept, a crest the friend had placed was used up in the save we loaded after them, and a host back in an older save told
-- its guest that the gate was open. Any copy; the marks are made-up ids, everything is put back as it was.
--   coop8_world_forget[name](whose)      "mine": what we remember of our own world; "theirs": the friend's changes waiting here
--   coop8_enemies_world_goes(kind, friend_here)   which of the two go with our own jump (pure)
--   coop8_settle_since(since, last, now, playing) the settled clock (pure)
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local F = coop8_world_forget
if type(F) ~= "table" then return "FAIL coop8_world_forget missing" end
if not (coop8_enemies_world_goes and coop8_settle_since) then return "FAIL world_goes / settle_since missing" end
local G, I, W, ID = coop8_gimmicks, coop8_items, coop8_world, "sm00_test@1.0,2.0,3.0"
local MINE = { [G] = { "mine", "lsent", "crate_state", "crate_broken", "cage_state", "cage_broken", "slot_state", "slot_event", "prog_state", "kd_state", "gs_state", "gb_state" },
    [I] = { "done", "seen" } }
local THEIRS = { [G] = { "pending", "pending_sync", "crate_pending", "cage_pending", "cage_friend", "slot_pending", "slotend_pending", "prog_pending", "kd_pending", "gs_pending", "gb_pending" },
    [I] = { "pending" }, [W] = { "pending", "pending_unlock" } }
local kept = {}                              -- (the real contents, put back at the end)
local function each(set, f) for t, names in pairs(set) do for _, k in ipairs(names) do f(t, k) end end end
local function keep(t, k)
    local c = {}
    for a, b in pairs(t[k] or {}) do c[a] = b end
    kept[#kept + 1] = { t, k, c }
end
each(MINE, keep) each(THEIRS, keep)
local function mark() local function f(t, k) t[k] = t[k] or {} t[k][ID] = { t = os.clock() } end each(MINE, f) each(THEIRS, f) end
local function count(set) local c, all = 0, 0 each(set, function(t, k) all = all + 1 if t[k] and t[k][ID] ~= nil then c = c + 1 end end) return c, all end
mark()
for _, f in pairs(F) do f("mine") end
want("mine left after mine", (count(MINE)), 0)
want("theirs left after mine", count(THEIRS), select(2, count(THEIRS)))
mark()
for _, f in pairs(F) do f("theirs") end
want("theirs left after theirs", (count(THEIRS)), 0)
want("mine left after theirs", count(MINE), select(2, count(MINE)))
-- the friend's own load reaches it; their Restart keeps it
mark()
for _, h in ipairs(coop8_event_handlers) do pcall(h, "eworld retry") end
want("theirs after their Restart", count(THEIRS), select(2, count(THEIRS)))
for _, h in ipairs(coop8_event_handlers) do pcall(h, "eworld load") end
want("theirs after their load", (count(THEIRS)), 0)
for _, k in ipairs(kept) do
    local t = k[1][k[2]]
    for a in pairs(t) do t[a] = nil end
    for a, b in pairs(k[3]) do t[a] = b end
end
local function goes(kind, here) local m, t = coop8_enemies_world_goes(kind, here) return tostring(m) .. " " .. tostring(t) end
want("our load, the friend here", goes("load", true), "true false")
want("our load, alone", goes("load", false), "true true")
want("our new game, alone", goes("new", false), "true true")
want("our Restart", goes("retry", false), "false false")
-- settled: the clock starts again after a gap nobody looked in (a load can be over by then)
local S = coop8_settle_since
want("first look", S(nil, 0, 10, true), 10)
want("goes on", S(10, 11, 11.5, true), 10)
want("not in play", S(10, 11, 11.5, false), nil)
want("a gap of 5 s", S(10, 11, 16, true), 16)
-- a re-sync keeps to "Supplies: Each your own"
want("item lines rule", coop8_items_resync_line ~= nil, true)
if coop8_items_resync_line then
    want("a supply, each their own", coop8_items_resync_line("x", 1, 2, true, false), nil)
    want("a supply, shared", coop8_items_resync_line("x", 1, 2, true, true), "ipick x 1 2")
    want("a key item, each their own", coop8_items_resync_line("x", 1, 2, false, false), "ipick x 1 2")
end
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "TWF PASS " .. n
