-- t_goals_rules.lua (dev test, audit 2026-12-18): taking the friend's objectives.
--   B9  a joiner behind / ahead (not following, its own chapter) keeps its own goals; the host's are kept for later.
--   B14 the friend's numbering starts again at their hello (a new friend, or theirs restarted with a slower clock).
--   B14 an objective list that can't be read (a load) isn't "no goals": nothing is sent or taken from it.
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (got == want and "" or " (wanted " .. tostring(want) .. ")")
end
local take, sh = coop8_goals_take, coop8_goals_shown
if not (take and sh) then return "FAIL coop8_goals_take / coop8_goals_shown missing" end
-- take(role, following, seq, friend_seq) -> "host" (we lead: not taken), "old", "keep" (stored, not shown), "apply"
check("host", take("host", false, 10, 1), "host")
check("guest, new", take("guest", true, 10, 1), "apply")
check("guest, old", take("guest", true, 10, 10), "old")
check("no roles yet, new", take(nil, false, 10, 1), "apply")
check("joiner following", take("joiner", true, 10, 1), "apply")
check("joiner behind / ahead", take("joiner", false, 10, 1), "keep")
-- the friend's hello starts their numbering again
local G = coop8_goals
local fs = G.friend_seq
G.friend_seq = 999999999999
for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, "hello 12") end
check("friend_seq after their hello", G.friend_seq, -1)
G.friend_seq = fs
-- an unreadable objective list
local real = sdk.get_managed_singleton
local ok, r = pcall(function()
    sdk.get_managed_singleton = function(n)
        if n == "app.ObjectiveManager" then return { call = function() return nil end } end
        return real(n)
    end
    return sh()
end)
sdk.get_managed_singleton = real
check("unreadable list read as", ok and r, nil)
local have = sh()
check("readable list read as a table", type(have), "table")
return (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out .. (bad > 0 and ("\n" .. table.concat(out, "\n")) or "")
