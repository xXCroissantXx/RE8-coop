-- t_shot_line.lua (dev test, audit 2026-12-18, A5): the friend's shot line with an effect id of -1 (the game's "none")
-- was dropped whole by its (%d+) pattern: no muzzle flash either. Pairs with a negative id are skipped, the rest play.
local p = coop8_weapons_parse_shot
if not p then return "FAIL coop8_weapons_parse_shot missing" end
local bad = {}
local function want(what, got, w) if tostring(got) ~= tostring(w) then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
local n, fc, fe, sc, se = p("wshot wp4000 12 3 -1 -1")
want("name", n, "wp4000") want("flash", fc .. "/" .. fe, "12/3") want("smoke", sc .. "/" .. se, "-1/-1")
want("plain", select(2, p("wshot wp4000 12 3 7 8")), 12)
want("not a shot line", p("wsnd wp4000 5"), nil)
local playable = coop8_weapons_effect_playable
if not playable then bad[#bad + 1] = "coop8_weapons_effect_playable missing" else
    want("-1/-1 playable", playable(-1, -1), false)
    want("12/3 playable", playable(12, 3), true)
    want("0/0 playable (as before)", playable(0, 0), true)
end
return #bad == 0 and "PASS" or ("FAIL " .. table.concat(bad, "; "))
