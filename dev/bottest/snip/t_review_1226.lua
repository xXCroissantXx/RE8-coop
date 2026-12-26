-- t_review_1226.lua (dev test, in play or at the menu): what the review of v0.7.0's new parts found
local bad, n = {}, 0
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local J = coop8_join_state
local role, phase, apart = J.role, J.phase, J.friend_apart
local ok, err = pcall(function()
    -- a guest still joining (the whole opening of a New Game) votes too
    J.role, J.phase = "joiner", "story"
    want("a joiner's vote goes out", coop8_join_allows("skipvote yes c10e100_00"), true)
    want("its world doesn't", coop8_join_allows("ekill x"), false)
    want("a joiner in our chapter is near", coop8_friend_apart(1), false)
    J.phase = "behind" want("a joiner behind isn't", coop8_friend_apart(1), true)
    J.role, J.phase, J.friend_apart = nil, nil, true want("a friend in another chapter isn't", coop8_friend_apart(1), true)
    local here = coop8_friends_here
    coop8_friends_here = function() return { { k = 1, s = {} } } end
    want("not counted", #coop8_friends_near(0), 0)
    J.friend_apart = nil want("counted", #coop8_friends_near(0), 1)
    coop8_friends_here = here
    -- the friend killed it while our bag was open: still theirs when it is worked in after
    local e = { friend_kill_t = 10.0, kill_t = 10.0 } coop8_enemies_hold_times(e, 5.0)
    want("the friend's kill waits too", e.friend_kill_t, 15.0)
end)
J.role, J.phase, J.friend_apart = role, phase, apart
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (bad[1] and ": " .. table.concat(bad, "; ") or "")
