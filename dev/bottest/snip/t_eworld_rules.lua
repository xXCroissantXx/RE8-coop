-- t_eworld_rules.lua (dev only; ruletest.py a_slots,ghost,enemies,gimmicks): "our world went" (eworld), said by any friend: it gets here from the second and third too, and what it takes back
-- is only what that friend said of theirs; the party's world is the host's (review 2026-12-30)
local n, bad = 0, {}
local function ok(what, v) n = n + 1 if not v then bad[#bad + 1] = what end end
local on, many, role = coop8_slots_on, coop8_many_friends, coop8_join_role
coop8_slots_on = { [1] = true, [2] = true, [3] = false }
ok("from the first friend", coop8_ev_from_ok(1, "eworld retry") == true)
ok("from the second", coop8_ev_from_ok(2, "eworld retry") == true)
ok("not from one who isn't here", coop8_ev_from_ok(3, "eworld retry") == false)
local gone = {} coop8_world_forget = coop8_world_forget or {} coop8_world_forget.test = function(w) gone[#gone + 1] = w end
local function say(l, from) gone = {} for _, h in ipairs(coop8_event_handlers) do pcall(h, l, from) end return table.concat(gone, ",") end
coop8_many_friends = function() return true end
coop8_join_role = function() return "guest" end
ok("a guest of three hears the host's world go: theirs is dropped", say("eworld load", 1):find("theirs", 1, true) ~= nil)
ok("another guest's: not the host's marks", say("eworld load", 2) == "")
coop8_join_role = function() return "host" end ok("the host of three: no guest's restart takes back its marks", say("eworld load", 1) == "" and say("eworld load", 2) == "")
coop8_many_friends = function() return false end
ok("two players: the friend's", say("eworld load", 1):find("theirs", 1, true) ~= nil)
coop8_world_forget.test, coop8_slots_on, coop8_many_friends, coop8_join_role = nil, on, many, role
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
