-- t_tough_rules.lua (dev test): the enemies' strength in co-op (the host's setting) and one hidden difficulty for everyone (coop8_tough.lua)
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    local same = got == w or type(got) == "number" and type(w) == "number" and math.abs(got - w) < 0.001
    if not same then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end
end
local R, A, M, T, P = coop8_tough_rates, coop8_tough_hit, coop8_tough_mode, coop8_tough_take, coop8_tough_players
if not (R and A and M and T and P) then return "FAIL coop8_tough_rates / _hit / _mode / _take / _players missing" end
-- what a hit of ours does, what a hit on us does: R(mode, players) -> give, receive
for _, c in ipairs({ { "normal", 2, 1, 1 }, { "normal", 4, 1, 1 }, { "more", 1, 1, 1 }, { "much", 1, 1, 1 }, { "more", 2, 1 / 1.5, 1 }, { "more", 3, 1 / 2, 1 },
                     { "more", 4, 1 / 2.5, 1 }, { "much", 2, 1 / 2, 1.25 }, { "much", 3, 1 / 3, 1.25 }, { "much", 4, 1 / 4, 1.25 }, { "junk", 3, 1, 1 }, { nil, 3, 1, 1 },
                     { "more", 9, 1 / 2.5, 1 }, { "more", 0, 1, 1 } }) do
    local g, r = R(c[1], c[2])
    want(tostring(c[1]) .. " with " .. c[2] .. ": give", g, c[3])
    want(tostring(c[1]) .. " with " .. c[2] .. ": receive", r, c[4])
end
-- what a hit does: what the game worked out times ours; a friend's as it was worked out in their game
want("our hit, normal", A(30, nil, 1), 30)
want("our hit, tougher", A(30, nil, 0.5), 15)
want("a friend's hit: as sent", A(36, 30, 1), 30)
want("a friend's hit, tougher: as sent (their game made it smaller)", A(18, 15, 0.5), 15)
want("a friend's hit on one that can't be hurt now", A(0, 30, 1), 0)
want("ours on one that can't be hurt", A(0, nil, 0.5), 0)
-- a word from a file or a friend
want("known", M("more"), "more")
want("unknown", M("x"), "normal")
want("none", M(nil), "normal")
-- the host's word: T(text) -> mode, players, point or nil
local m, p, pt = T("tough more 3 4120")
want("mode", m, "more") want("players", p, 3) want("point", pt, 4120)
want("not ours", (T("toughx more 3 4120")), nil)
want("cut short", (T("tough more")), nil)
want("a mode of a newer version", (T("tough hell 2 100")), "normal")
want("a point out of range", select(3, T("tough more 2 999999")), nil)
-- whose rank it is: the main story's, Shadows of Rose's or The Mercenaries' (review 2026-12-26: Rose's was put into a friend's main story)
want("which game's", select(4, T("tough more 2 4120 rose")), "rose") want("which game's, point", select(3, T("tough more 2 4120 rose")), 4120)
want("not told", select(4, T("tough more 2 4120")), nil)
-- how many play: up at once, down only once somebody has been gone for a while (a load isn't leaving)
local s = {}
want("alone", P(s, 1, 0), 1)
want("a friend comes", P(s, 2, 1), 2)
want("they load", P(s, 1, 5), 2)
want("back", P(s, 2, 25), 2)
want("gone a moment", P(s, 1, 26), 2)
want("gone for good", P(s, 1, 60), 1)
want("three", P(s, 3, 61), 3)
want("one of them left", P(s, 2, 62), 3)
want("one of them left, a while on", P(s, 2, 95), 2)
return #bad == 0 and ("PASS " .. n .. "/" .. n) or ("FAIL " .. table.concat(bad, "\nFAIL "))
