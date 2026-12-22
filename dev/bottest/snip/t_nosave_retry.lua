-- t_nosave_retry.lua (dev test): a Restart in the host's world (coop8_hostworld.lua). With no save on the disk the game's own
-- hangs behind its error box (bot A, 2026-12-16): the host's world is loaded without one instead. The calls are stood in for.
if not coop8_hostworld_retry_way then return "FAIL coop8_hostworld_retry_way missing" end
local bad, n = {}, 0
local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local way = coop8_hostworld_retry_way
check("our own game", way(false, true, true), "game")
check("a save on the disk", way(true, false, true), "game")
check("none, the world is here", way(true, true, true), "bare")
check("none, no world here", way(true, true, false), "ask")
check("the host's new game, nothing saved in it", way(false, false, true, true), "ask")
-- what is kept on the disk about it
local function kept(t) local b, s = coop8_hostworld_state(t) return tostring(b) .. " " .. tostring(s) end
check("kept: nothing", kept(nil), "false false")
check("kept: our own world", kept("in our own world\n"), "false false")
check("kept: the host's", kept("in the host's world\n"), "true false")
check("kept: the host's, no save", kept("in the host's world\nno save under it\n"), "true true")
-- a load without a save comes with nothing in the game's list; with something in it, it is a save the player loads
local function at(s) s.world = true return coop8_hostworld_at_load(s, 1000) end
-- (review 2026-12-22) a Restart in the host's new game, with a save's records still in the list: the host's world all the same
check("the host's new game, records in the list", at({ bare = true, arm_t = 990, count = 700, fresh = true }), "swap")
check("a load without a save", at({ bare = true, arm_t = 990, count = 0 }), "swap")
check("  that took long", at({ bare = true, arm_t = 10, count = 0 }), "swap")
check("the jump never came, then a save of theirs", at({ bare = true, arm_t = 990, count = 700 }), "own")
check("  a Restart in it", at({ bare = true, arm_t = 10, count = 700, borrowed = false, retry_t = 999 }), "own")
-- (audit 2026-12-18, D11) a bare load asked long ago that never came, then a Restart in the host's world: the host's again
check("  a Restart in the host's world after it", at({ bare = true, arm_t = 10, count = 700, borrowed = true, retry_t = 999 }), "swap")
-- the hook's part: is the game's own Restart skipped, and what is done instead
local W = coop8_hostworld
local was = { W.borrowed, W.text, W.mine, W.retry_t, W.bare_start, W.arm_t, W.bare }
local was2 = { W.nosave, W.capture, coop8_coopsave_leave, coop8_coopsave_load_next, coop8_hostworld_loading }
local none, load, ask, restart, say = coop8_coopsave_none, coop8_hostworld_load_bare, coop8_hostworld_ask, coop8_coopsave_restart, coop8_join_say
local ok, err = pcall(function()
    local did, told, answer, yes = "", "", nil, true
    coop8_coopsave_none = function() return yes end
    coop8_hostworld_load_bare = function(_, keep) did = did .. "load" .. (keep and "+things " or " ") return true end
    coop8_hostworld_ask = function(_, _, done) did = did .. "ask " answer = done return true end
    coop8_coopsave_restart = function() did = did .. "game " end
    coop8_join_say = function(t) told = t end
    local function press(b, t, m) W.borrowed, W.text, W.mine, W.arm_t, W.bare, did = b, t, m, nil, nil, "" return tostring(coop8_hostworld_on_retry()) .. " " .. did end
    check("no save: ours instead, with our things", press(true, "w", "m"), "true load+things ")
    check("  no things noted yet", press(true, "w", nil), "true load+things ")
    check("    (they are noted now)", W.capture, true)
    check("no world here: asked for", press(true, nil, "m"), "true ask ")
    W.text = "w" answer(true)
    check("  and then loaded", did, "ask load+things ")
    press(true, nil, nil) answer(false, "no answer from their game")
    check("  or told", told:find("Quit to the main menu and join again.", 1, true) ~= nil and did == "ask ", true)
    check("our own game", press(false, "w", "m"), "false game ")
    -- (review 2026-12-22) following the host's new game, before the first save there: the game's own Restart loaded the guest's own old save
    local C, host = coop8_coopsave, coop8_coopsave_host
    local c = { C.coop, C.host, C.slot, C.from, C.alone }
    C.coop, C.host, C.slot, C.from, C.alone = true, "H", nil, nil, false
    coop8_coopsave_host = function() return "H" end
    yes = false
    check("the host's new game: their world asked for", press(false, "old", "old things"), "true ask ")
    W.text = "w" answer(true)
    check("  and loaded, with our things of now", did .. tostring(W.mine), "ask load+things nil")
    press(false, nil, nil) C.coop = false did = "" answer(true) C.coop = true
    check("  not once we're out of it", did, "")
    C.slot = 5
    check("  saved at a typewriter: that save", press(false, "w", "m"), "false game ")
    C.slot, C.alone = nil, true
    check("  a save in doubt, on our own", press(false, "w", "m"), "false game ")
    C.alone = false
    coop8_coopsave_host = function() return nil end
    check("  the host gone: the game's own", press(false, "w", "m"), "false game ")
    coop8_coopsave_host = host
    C.coop, C.host, C.slot, C.from, C.alone = c[1], c[2], c[3], c[4], c[5]
    yes = true
    -- given up meanwhile: the answer pulls nobody back
    press(true, nil, "m") W.borrowed = false did = "" answer(true)
    check("quit to the menu before the world came", did, "")
    press(true, nil, "m") W.retry_t = nil did = "" answer(true)
    check("another start before it came", did, "")
    press(true, nil, "m") coop8_hostworld_loading = function() return true end did = "" answer(true)
    check("on the way out when it came", did, "")
    coop8_hostworld_loading = was2[5]
    -- pressed twice; and once more when the jump never came
    W.text, W.bare, W.arm_t, did = "w", true, os.clock(), ""
    check("pressed twice", tostring(coop8_hostworld_on_retry()) .. did, "true")
    W.bare, W.arm_t, did = true, os.clock() - 60, ""
    check("the first one never came", tostring(coop8_hostworld_on_retry()) .. " " .. did, "true load+things ")
    -- "Reset scripts", or one failed look: the mark says it
    yes = false
    W.nosave = true
    check("not sure now, but came in without a save", press(true, "w", "m"), "true load+things ")
    W.nosave = false
    check("a save on the disk: the game's own", press(true, "w", "m"), "false game ")
    -- a new game, or another load: nothing of it stays armed
    coop8_coopsave_leave, coop8_coopsave_load_next = function() end, function() end
    W.borrowed, W.nosave, W.bare, W.arm_t, W.bare_start = false, true, true, os.clock(), { done = function() end }
    coop8_hostworld_on_other_start("test")
    check("a new game: not armed", W.bare == nil and W.bare_start == nil and W.arm_t == nil, true)
    check("  and no mark", not W.nosave, true)
end)
W.nosave, W.capture, coop8_coopsave_leave, coop8_coopsave_load_next, coop8_hostworld_loading = was2[1], was2[2], was2[3], was2[4], was2[5]
coop8_coopsave_none, coop8_hostworld_load_bare, coop8_hostworld_ask, coop8_coopsave_restart, coop8_join_say = none, load, ask, restart, say
W.borrowed, W.text, W.mine, W.retry_t, W.bare_start, W.arm_t, W.bare = was[1], was[2], was[3], was[4], was[5], was[6], was[7]
if not ok then return "FAIL error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
