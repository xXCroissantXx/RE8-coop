-- t_vote_rules.lua (rule test, no game): who has to agree before a cutscene is skipped (coop8_vote.lua)
local n, bad = 0, {}
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(want) end end
if not coop8_vote_count then return "FAIL coop8_vote.lua missing" end
local function count(what, v, here, now, have, need)
    local h, k = coop8_vote_count(v, here, now)
    eq(what .. " have", h, have) eq(what .. " need", k, need)
end
-- the rule
eq("rule", coop8_vote_rule("all"), "all") eq("rule off", coop8_vote_rule("anyone"), "anyone") eq("rule junk", coop8_vote_rule("x"), "anyone") eq("rule nil", coop8_vote_rule(nil), "anyone")
-- the words
for _, w in ipairs({ "in", "yes", "out" }) do eq("vote " .. w, (coop8_vote_take("skipvote " .. w)), w) end
eq("vote junk", (coop8_vote_take("skipvote maybe")), nil) eq("vote long", (coop8_vote_take("skipvote yes c1 c2")), nil) eq("vote other", (coop8_vote_take("skip")), nil)
-- 20 s into a scene: friends watching it count, others don't
local v = { since = 0, mine = false, theirs = { [1] = "in" } }
count("nobody yet", v, { 1 }, 20, 0, 2)
v.mine = true
count("ours", v, { 1 }, 20, 1, 2)
v.theirs[1] = "yes"
count("both", v, { 1 }, 20, 2, 2)
count("they left the game", { since = 0, mine = true, theirs = { [1] = "in" } }, {}, 20, 1, 1)
count("they aren't watching", { since = 0, mine = true, theirs = { [1] = "out" } }, { 1 }, 20, 1, 1)
count("never heard of", { since = 0, mine = true, theirs = {} }, { 1 }, 20, 1, 1)
-- the first seconds: their scene may just be starting
count("just started", { since = 0, mine = true, theirs = { [1] = "out" } }, { 1 }, 2, 1, 2)
count("just started, unheard", { since = 0, mine = true, theirs = {} }, { 1 }, 2, 1, 2)
-- four players
local four = { since = 0, mine = true, theirs = { [1] = "yes", [2] = "in", [3] = "out" } }
count("four", four, { 1, 2, 3 }, 20, 2, 3)
four.theirs[2] = "yes"
count("four, all who watch", four, { 1, 2, 3 }, 20, 3, 3)
-- a yes is for the scene it was said in: the next one, right behind it, needs its own (review 2026-12-26)
local w, at = coop8_vote_take("skipvote yes c21e210_00") eq("vote with its scene", tostring(w) .. " " .. tostring(at), "yes c21e210_00")
eq("a scene's name cut", select(2, coop8_vote_take("skipvote yes " .. ("x"):rep(60))), nil)
count("their yes, for this scene", { since = 0, mine = true, theirs = { "yes" }, at = { "a" }, scenes = { a = true, b = true } }, { 1 }, 20, 2, 2)
count("their yes, for the one before", { since = 0, mine = true, theirs = { "yes" }, at = { "a" }, scenes = { b = true } }, { 1 }, 20, 1, 2)
count("scene not known", { since = 0, mine = true, theirs = { "yes" }, at = {}, scenes = { b = true } }, { 1 }, 20, 2, 2)
-- a friend's "skip" with everyone to agree: only for a scene that runs here now, never kept for the next one
for _, c in ipairs({ { "all", true, true }, { "all", false, false }, { "anyone", false, true }, { "anyone", true, true } }) do
    eq("friend's skip, " .. c[1] .. " running " .. tostring(c[2]), coop8_vote_takes_skip and coop8_vote_takes_skip(c[1], c[2]), c[3])
end
-- a clock that starts again (a reload) never locks it
count("clock back", { since = 100, mine = true, theirs = { [1] = "out" } }, { 1 }, 3, 1, 1)
-- split screen, one picture for both: player 1's Skip counts for the two of them (player 2's game doesn't hear its player then)
do
    local one, host, rule = coop8_split_one_screen, coop8_enemies_is_host, coop8_skip_rule
    coop8_enemies_is_host, coop8_skip_rule = function() return true end, "all"
    coop8_split_one_screen = function() return true end eq("one picture for both", coop8_vote_rule_now(), "anyone")
    coop8_split_one_screen = function() return false end eq("a screen each", coop8_vote_rule_now(), "all")
    coop8_split_one_screen, coop8_enemies_is_host, coop8_skip_rule = one, host, rule
end
-- what is said
eq("said ours", coop8_vote_text(1, 2, nil), "You voted to skip (1 of 2)")
eq("said theirs", coop8_vote_text(1, 2, "Alex"), "Alex wants to skip (1 of 2). Press Skip to agree.")
eq("said theirs, we did", coop8_vote_text(2, 3, "Alex", true), "Alex wants to skip too (2 of 3)")
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (bad[1] and ": " .. table.concat(bad, "; ") or "")
