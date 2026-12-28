-- t_join_hits.lua (pure dev test): a joiner that is in the host's world tells its OWN hits at once (2026-12-27: a third player dropped into Lady
-- Dimitrescu's last form; its hits of the first ~12 s, the join's own time, were never told and her health was put back). Nothing else more than before.
local J, H = coop8_join_state, coop8_hostworld
local S = coop8_coopsave
if not (J and coop8_join_our_hit and H and S) then return "FAIL: coop8_join_our_hit missing" end
local bad, n = {}, 0
-- (whose world and which chapter: a friend who left for another chapter, or joined another host from that world, stays "in the host's world" by
-- H.borrowed alone: review 2026-12-27)
local was = { J.role, H.borrowed, J.phase, J.host_chapter, S.coop, S.host, coop8_current_chapter, coop8_coopsave_host }
J.phase, J.host_chapter, S.coop, S.host = "story", "Chapter2_3", true, "hostA"
local mine, peer = "Chapter2_3", "hostA"
coop8_current_chapter = function() return mine end
coop8_coopsave_host = function() return peer end
local function want(what, text, hit, ok)
    n = n + 1
    local got
    if hit then coop8_join_our_hit(function() got = coop8_join_allows(text) end) else got = coop8_join_allows(text) end
    if got ~= ok then bad[#bad + 1] = what .. ": " .. text .. " -> " .. tostring(got) end
end
local HIT = { "ehn a/b x 1", "ehd a/b 24.0", "ehp a/b 900.0", "ekill a/b" }
J.role, H.borrowed = "joiner", true
for _, t in ipairs(HIT) do want("our hit, host's world", t, true, true) want("no hit of ours", t, false, false) end
for _, t in ipairs({ "door x 1 1 0 0 0", "flow x 1", "espawn x", "edone x", "eaggro x", "epart x 1 1 0 9000 0", "ipick x 1 1" }) do want("during a hit", t, true, false) end
H.borrowed = false
for _, t in ipairs(HIT) do want("our own old world", t, true, false) end
J.role, H.borrowed = "joiner", true
local ok = pcall(coop8_join_our_hit, function() error("x") end)
want("after an error in a hit", "ehp a/b 900.0", false, false)
for _, ph in ipairs({ "behind", "ahead" }) do J.phase = ph want("apart: " .. ph, "ekill a/b", true, false) end
J.phase = "wait_chapter"
want("same chapter, settling", "ehd a/b 24.0", true, true)
J.host_chapter = nil want("the host's chapter not told yet", "ekill a/b", true, false)
J.host_chapter, mine = "Chapter2_3", "Chapter2_4" want("played on into another chapter", "ekill a/b", true, false)
mine, peer = "Chapter2_3", "hostB" want("another host's game", "ehp a/b 900.0", true, false)
peer = nil want("whose game isn't known", "ehp a/b 900.0", true, false)
peer, S.host = "hostA", nil want("a load that went wrong", "ekill a/b", true, false)
S.host = "hostA" want("all right again", "ekill a/b", true, true)
J.role, H.borrowed = "guest", false
for _, t in ipairs(HIT) do want("joined", t, false, true) end
J.role, H.borrowed, J.phase, J.host_chapter, S.coop, S.host, coop8_current_chapter, coop8_coopsave_host = table.unpack(was, 1, 8)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
