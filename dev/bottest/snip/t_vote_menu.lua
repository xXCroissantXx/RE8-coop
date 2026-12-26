-- t_vote_menu.lua (dev test): the "Skip cutscenes" setting: Anyone from the start (an old file too), Anyone > Everyone agrees > Anyone,
-- said to coop8_vote.lua; in a friend's session the host's shows and ours can't be picked.
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local S, X = coop8_menu_settings_from, coop8_menu_skip_item
want("no file", S(nil).skip, "anyone")
want("an older file", S({ messages = false }).skip, "anyone")
want("kept", S({ skip = "all" }).skip, "all")
if not X then bad[#bad + 1] = "coop8_menu_skip_item missing" return "FAIL " .. table.concat(bad, "; ") end
local function value() local _, v = X.label() return v end
local lead, rule, was = coop8_tough_now, coop8_vote_rule_now, coop8_skip_rule
local ours = true
coop8_tough_now = function() return "normal", ours end
for _ = 1, 2 do
    X.run()
    want("said (" .. tostring(coop8_skip_rule) .. ")", value(), coop8_skip_rule == "all" and "Everyone agrees" or "Anyone")
end
want("round", coop8_skip_rule, was)
ours, coop8_vote_rule_now = false, function() return "all" end
want("the host's shows", value(), "Everyone agrees (host)")
X.run()
want("a guest doesn't pick", coop8_skip_rule, was)
coop8_tough_now, coop8_vote_rule_now = lead, rule
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
