-- t_enemy_bar.lua (dev test, pure + menu; owner 2026-12-19: "can you add a health bar for enemies so we can make sure
-- the health pool is shared and both of our damages are being reflected" - over the enemy, on/off on the Co-op page).
-- A thin bar over an enemy once its health drops (by either player: the friend's hits land here as damage too), full
-- for BAR_SHOW s after the last drop, then fading out over BAR_FADE s; gone at once when it dies.
--   coop8_marker_bar_hit(prev, cur)            true: the health went down
--   coop8_marker_bar_alpha(hit_t, now, dead)   0..1
--   coop8_menu_enemy_bar_item                  the Settings line: "Enemy health" On / Off, coop8_enemy_bars
local f, g, item = coop8_marker_bar_hit, coop8_marker_bar_alpha, coop8_menu_enemy_bar_item
if not (f and g and item) then return "FAIL coop8_marker_bar_hit / coop8_marker_bar_alpha / coop8_menu_enemy_bar_item missing" end
local bad, out = 0, {}
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("hit", f(800, 700), true)
check("the same", f(800, 800), false)
check("healed", f(700, 800), false)
check("first seen", f(nil, 800), false)
check("never hit", g(nil, 100, false), 0)
check("just hit", g(99, 100, false), 1)
check("4 s on", g(96, 100, false), 1)
check("half faded", g(100 - 4.5, 100, false), 0.5)
check("6 s on", g(94, 100, false), 0)
check("dead", g(99.5, 100, true), 0)
local l1, v1 = item.label()
item.run(0)
local _, v2 = item.label()
item.run(0)
local _, v3 = item.label()
check("the line", l1, "Enemy health")
check("switched", v1 ~= v2 and v3 == v1 and (coop8_enemy_bars == (v3 == "On")), true)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
