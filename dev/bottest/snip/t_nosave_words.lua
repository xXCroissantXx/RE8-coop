-- t_nosave_words.lua (dev test, in play): what a player with no save is told when they load the host's world from their own new
-- game (coop8_hostworld.lua): never "since your last save", and when it can't be loaded, that their own game goes on. Nothing is
-- loaded: the load itself is replaced. Result in TNWO.result.
local bad, n = {}, 0
local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local none, bare, say = coop8_coopsave_none, coop8_hostworld_load_bare, coop8_join_say
local function hint(no_save)
    coop8_coopsave_none = function() return no_save end
    local page
    coop8_hostworld_line(function(p) page = p end, function() end).run()
    local ok, h = pcall(function() return page.build()[1].hint end)
    coop8_coopsave_none = none
    return tostring(h)
end
check("with a save", hint(false):find("since your last save is lost", 1, true) ~= nil, true)
check("no save: no last save", hint(true):find("last save", 1, true), nil)
check("no save: says what is lost", hint(true):find("You have no save: anything else you did in this game is lost.", 1, true) ~= nil, true)
local W, said, t0 = coop8_hostworld, {}, os.clock()
coop8_join_say = function(t) said[#said + 1] = t end
coop8_coopsave_none = function() return true end
coop8_hostworld_load_bare = function() return false end
local mine = W.mine
W.start = true
TNWO = { result = nil }
local T = TNWO
re.on_application_entry("UpdateBehavior", function()
    if T.result or TNWO ~= T then return end
    if #said == 0 and os.clock() - t0 < 5 and os.clock() >= t0 then return end
    coop8_join_say, coop8_coopsave_none, coop8_hostworld_load_bare = say, none, bare
    W.mine, W.start = mine, nil
    check("couldn't be loaded: our game goes on", tostring(said[1]):match("^Couldn't load .+'s world%. Your game goes on as it is%.$") ~= nil and "yes" or said[1], "yes")
    T.result = (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
end)
return "running"
