-- t_nosave_rules.lua (dev test): has this player no saves at all? (coop8_coopsave.lua) Only when the game's list, its main
-- menu and the save folder all say so; anything not known counts as "has saves".
if not (coop8_coopsave_none_rule and coop8_coopsave_none and coop8_coopsave_disk and coop8_lobby_menu_save) then return "FAIL coop8_coopsave_none_rule missing" end
local bad, n = {}, 0
local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local rule = function(a) return (coop8_coopsave_none_rule(a)) end
local yes = { used = 0, idle = true, menu = false, disk = 0 }
local function with(k, v) local t = {} for a, b in pairs(yes) do t[a] = b end t[k] = v return t end
check("all say none", rule(yes), true)
for k, v in pairs({ used = 1, idle = false, menu = true, disk = 1 }) do check(k .. " says there is one", rule(with(k, v)), false) end
for _, k in ipairs({ "used", "idle", "menu", "disk" }) do check(k .. " not known", rule(with(k, nil)), false) end
check("nothing known", rule({}), false)
-- (review 2026-12-22) none in the story we're in, while the other's are in the table: it has been read, there are none
check("the other story's saves are there", rule({ used = 0, idle = true, other = true, menu = true, disk = 7 }), true)
check("  the table is busy", rule({ used = 0, idle = false, other = true }), false)
check("  one here too", rule({ used = 1, idle = true, other = true }), false)
-- came into the host's world without one (kept on the disk): from then on only the game's own table can say otherwise, so
-- "Reset scripts" or one failed look doesn't send a Restart or a typewriter the way that needs a save (review 2026-12-16)
check("came in without one, nothing else known", rule({ used = 0, mark = true }), true)
check("  a save since", rule({ used = 1, mark = true }), false)
check("  the table not read", rule({ mark = true }), false)
-- this copy: it has saves
check("this copy has saves", coop8_coopsave_none(), false)
check("its slots are read", next(coop8_coopsave_stamps() or {}) ~= nil, true)
check("its files are seen on the disk", (coop8_coopsave_disk() or 0) > 0, true)
-- the menu: kept from the last time it was open; a list still being filled says nothing
local seen, fake = coop8_menu_save_seen, coop8_lobby_menu_types_fake
local C, L, N = 3262971958, 1897732989, 3589534347
local function menu(t) coop8_lobby_menu_types_fake = t return coop8_lobby_menu_save() end
coop8_menu_save_seen = nil
check("never seen", menu({}), nil)
check("no save", menu({ [N] = true }), false)
check("  kept once it's gone", menu({}), false)
check("Continue", menu({ [N] = true, [C] = true }), true)
check("Load Game only", menu({ [N] = true, [L] = true }), true)
check("  kept", menu({}), true)
coop8_menu_save_seen, coop8_lobby_menu_types_fake = seen, fake
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
