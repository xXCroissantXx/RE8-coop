-- t_enemy_handover.lua (dev test, pure): a game following an enemy takes it back only when its player is clearly
-- nearer (RELEASE_MARGIN m) for RELEASE_HOLD s (playtest 2026-11-29: control flipped every few s between two
-- players at similar distances, each flip snapping the lycans: rubberbanding).
-- coop8_enemies_take_back(d_me, d_friend, nearer_since, now) -> take (bool), nearer_since (to keep)
local f = coop8_enemies_take_back
if not f then return "FAIL coop8_enemies_take_back missing" end
local out, bad = {}, 0
local function check(what, dm, df, since, now, want_take, want_since)
    local take, s2 = f(dm, df, since, now)
    local ok = take == want_take and s2 == want_since
    if not ok then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: take=%s since=%s (want %s, %s)", ok and "PASS" or "FAIL", what, tostring(take), tostring(s2), tostring(want_take), tostring(want_since))
end
check("2 m nearer (old rule would flip)", 5, 7, nil, 100, false, nil)
check("8 m nearer, just now", 4, 12, nil, 100, false, 100)
check("8 m nearer for 1 s", 4, 12, 100, 101, false, 100)
check("8 m nearer for 2 s", 4, 12, 100, 102, true, nil)
check("was nearer, now not", 9, 10, 100, 101, false, nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
