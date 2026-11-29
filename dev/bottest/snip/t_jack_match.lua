-- t_jack_match.lua (dev test, pure): a grab's controller moves with the enemy, so its "name@x,y,z" key differs a
-- little between the games (playtest 2026-11-29: ch01_0000_ch1301g46_00_A@-13.0 / -13.1 / -13.2 / -12.9). The
-- receiver takes the exact key, else the same name nearest to the friend's body (within 5 m).
local W = coop8_weapons
if not W or not W.match_jack then return "FAIL coop8_weapons.match_jack missing" end
local out, bad = {}, 0
local cands = {
    { key = "PlayerLadder_Up@10.0,0.0,5.0", name = "PlayerLadder_Up", x = 10, y = 0, z = 5 },
    { key = "ch01_0000_ch1301g46_00_A@-12.6,-45.3,159.9", name = "ch01_0000_ch1301g46_00_A", x = -12.6, y = -45.3, z = 159.9 },
    { key = "ch01_0000_ch1301g46_00_A@40.0,-45.3,159.9", name = "ch01_0000_ch1301g46_00_A", x = 40, y = -45.3, z = 159.9 },
}
local function check(what, key, fx, fy, fz, want)
    local got = W.match_jack(key, cands, fx, fy, fz)
    local gk = got and got.key or nil
    if gk ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", gk == want and "PASS" or "FAIL", what, tostring(gk), tostring(want))
end
check("exact key", "PlayerLadder_Up@10.0,0.0,5.0", 0, 0, 0, "PlayerLadder_Up@10.0,0.0,5.0")
check("moved grab, nearest same name", "ch01_0000_ch1301g46_00_A@-13.1,-45.3,159.6", -13, -45, 159.5, "ch01_0000_ch1301g46_00_A@-12.6,-45.3,159.9")
check("same name but far from the friend", "ch01_0000_ch1301g46_00_A@-13.1,-45.3,159.6", 100, -45, 0, nil)
check("other name", "Nothing@1.0,1.0,1.0", 10, 0, 5, nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
