-- t_enemy_aggro.lua (dev test, pure): a lycan our player hurts turns on our player (owner 2026-12-01, choosing how a
-- lycan picks who to attack: the nearest player, "plus a lycan you shoot turns on you for a few seconds, so you can
-- pull one off your friend"). Each enemy has at most one claim, E.aggro[id] = { mine = bool, t = when }: ours (our
-- player hurt it: this game runs it) or the friend's. A claim holds AGGRO_S (6 s, renewed by each hit); a fresh claim
-- of the other player's (under AGGRO_MIN, 2 s) can't be taken over, so two players shooting one lycan don't flip it on
-- every shot; two claims at once: the host's holds.
--   coop8_enemies_aggro_active(a, now, mine)   a claim of ours (mine true) / the friend's (false) holding now
--   coop8_enemies_aggro_may_claim(a, now)      may our player's hit claim it
--   coop8_enemies_aggro_accept(a, now, host)   does the friend's claim take it from us
local active, may, accept = coop8_enemies_aggro_active, coop8_enemies_aggro_may_claim, coop8_enemies_aggro_accept
if not (active and may and accept) then return "FAIL coop8_enemies_aggro_active / _may_claim / _accept missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("no claim: none holding (ours)", active(nil, 10, true), false)
check("ours 5 s old: holding", active({ mine = true, t = 10 }, 15, true), true)
check("ours 5 s old: not the friend's", active({ mine = true, t = 10 }, 15, false), false)
check("ours 6.5 s old: over", active({ mine = true, t = 10 }, 16.5, true), false)
check("the friend's 2 s old: holding", active({ mine = false, t = 10 }, 12, false), true)
check("no claim: our hit may claim", may(nil, 10), true)
check("the friend's 1 s old: our hit may not take it", may({ mine = false, t = 10 }, 11), false)
check("the friend's 2.5 s old: our hit may", may({ mine = false, t = 10 }, 12.5), true)
check("ours already: our hit renews it", may({ mine = true, t = 10 }, 10.5), true)
check("no claim: the friend's claim takes it", accept(nil, 10, true), true)
check("ours 1 s old, we host: the friend's at the same time doesn't", accept({ mine = true, t = 10 }, 11, true), false)
check("ours 1 s old, they host: the friend's does", accept({ mine = true, t = 10 }, 11, false), true)
check("ours 3 s old, we host: the friend's does", accept({ mine = true, t = 10 }, 13, true), true)
-- each hit renews our claim; "eaggro" goes again once the last one sent is a second old - not only when the claim is
-- (review 2026-12-01: hits under a second apart sent one, and the friend's view of the claim ran out after 6 s)
--   coop8_enemies_aggro_claim(a, now) -> the new claim, whether to send "eaggro"
local claim = coop8_enemies_aggro_claim
check("aggro_claim function", claim ~= nil, true)
if claim then
    local a, send = claim(nil, 10)
    check("first hit: sent", send and a.mine and a.t == 10, true)
    a, send = claim(a, 10.5)
    check("0.5 s on: renewed, not sent", (not send) and a.t == 10.5, true)
    a, send = claim(a, 10.9)
    check("0.9 s on: renewed, not sent", (not send) and a.t == 10.9, true)
    a, send = claim(a, 11.2)
    check("1.2 s after the last sent, hits all along: sent again", send and a.t == 11.2, true)
    local b
    b, send = claim({ mine = false, t = 3 }, 10)
    check("over the friend's (old) claim: sent", send and b.mine, true)
end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
