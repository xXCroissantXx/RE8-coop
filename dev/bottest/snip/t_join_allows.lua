-- t_join_allows.lua (pure dev test): what a JOINER may send (coop8_join_allows). Its own body's look and its weapon
-- (gparts, wequip, wres, wpose, wsnd, wshot, wlegs, wext, wjack, wpick, wcarry) go out at once: the host saw the
-- joiner with no knife (bots 2026-11-29: wequip held back for the whole join). Its world state (doors, props, crates,
-- crest slots, story, items, enemies) stays held back until the join is over. Its character (look) goes out too, and
-- the discard drops both ways (idrop / idropok): held back, the host saw the joiner as Ethan for the whole join, and
-- the host's discards came back to it while the joiner kept them too (review 2026-11-30).
local J = coop8_join_state
if not (J and coop8_join_allows) then return "FAIL: coop8_join missing" end
local saved_role = J.role
J.role = "joiner"
local bad = {}
local function want(text, ok) local got = coop8_join_allows(text) if got ~= ok then bad[#bad + 1] = text .. " -> " .. tostring(got) end end
for _, t in ipairs({ "gparts 1201:3,4", "wequip ri3022_Inventory x", "wres a b", "wpose 2001 30", "wsnd a 1", "wshot a 0 0 0 0",
    "wlegs 2", "wext -", "wjack -", "wpick 1 2 3", "wcarry -", "hello 0", "joinsync", "erank 5", "goalsask",
    "look heisenberg", "idrop ab12 1179972000 5 1.00 2.00 3.00 Chapter2_1", "idropok ab12 got", "idropok ab12 bag", "worldask 900001 1" }) do want(t, true) end
for _, t in ipairs({ "door x 1 1 0 0 0", "fsm x y", "fsmsync x y", "crate x", "useslot x", "prog x 1", "flow x 1", "chapter x",
    "ipick x 1 1", "ikey x", "espawn x", "edone x", "ekill x", "ehp x 1", "scene x", "skip x", "goals x", "wrong" }) do want(t, false) end
J.role = saved_role
return (#bad == 0 and "PASS" or "FAIL") .. " joiner sends its body and weapon, holds its world back" .. (#bad > 0 and (": " .. table.concat(bad, "; ")) or "")
