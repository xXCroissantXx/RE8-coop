-- t_carry_host_only.lua (dev test, anywhere, < 1 s; owner 2026-12-21: "only the host should hold baby rose"): the
-- decision of coop8_carry.lua, pure. coop8_carry_host_only(guest, friend_here, wish, holding, lent, apart_for) ->
-- what to do with the baby now ("take" out of our hands, "give" back, nil), and whether our own baby is hidden.
local n, bad = 0, {}
local function is(name, got, want)
    n = n + 1
    if got ~= want then bad[#bad + 1] = name .. ": got " .. tostring(got) .. ", want " .. tostring(want) end
end
local f = coop8_carry_host_only
if not f then return "TCH FAIL no coop8_carry_host_only" end
local function act(...) local a = f(...) return a end
local function hid(...) local _, h = f(...) return h end
-- a guest whose game wants the baby in its arms, the host here
is("guest, holding: taken", act(true, true, true, true, false, 0), "take")
is("guest, not holding: nothing more to do", act(true, true, true, false, false, 0), nil)
is("guest, not holding: our own baby is hidden", hid(true, true, true, false, false, 0), true)
is("guest, holding (this very moment): hidden already", hid(true, true, true, true, false, 0), true)
-- lent for a scene of the host's (the crib): left alone, shown
is("guest, lent for a scene, holding: left", act(true, true, true, true, true, 0), nil)
is("guest, lent for a scene, not holding yet: given", act(true, true, true, false, true, 0), "give")
is("guest, lent: shown", hid(true, true, true, true, true, 0), false)
-- the game doesn't want the baby carried (before the opening scene's end, after the crib): never touched
is("guest, no wish: nothing", act(true, true, false, false, false, 0), nil)
is("guest, no wish: shown", hid(true, true, false, false, false, 0), false)
is("guest, wish unknown: nothing", act(true, true, nil, false, false, 0), nil)
-- the host, or no session: the game's own way; a baby we took is given back
is("host, holding: nothing", act(false, true, true, true, false, 0), nil)
is("host, the game wants it and we don't hold it: given back", act(false, true, true, false, false, 99), "give")
is("host: shown", hid(false, true, true, false, false, 99), false)
-- the host not here (their samples stopped): given back only once that has lasted (blips of a few s change nothing)
is("guest, friend gone 2 s: still withheld (nothing)", act(true, false, true, false, false, 2), nil)
is("guest, friend gone 2 s: still hidden", hid(true, false, true, false, false, 2), true)
is("guest, friend gone 2 s, holding: still taken", act(true, false, true, true, false, 2), "take")
is("guest, friend gone 6 s: given back", act(true, false, true, false, false, 6), "give")
is("guest, friend gone 6 s: shown", hid(true, false, true, false, false, 6), false)
is("guest, friend gone 6 s, holding: left", act(true, false, true, true, false, 6), nil)
-- the sound line
local sf, sp = coop8_carry_snd_format, coop8_carry_snd_parse
if not (sf and sp) then return "TCH FAIL no sound line functions" end
is("sound line", sf("pl5000_Head", 735602958), "wcsnd pl5000_Head 735602958")
local a, b = sp("wcsnd pl5000_Head 735602958")
is("sound line read: name", a, "pl5000_Head") is("sound line read: id", b, 735602958)
is("sound line: another line", sp("wcarry -"), nil)
is("sound line: a name that isn't the baby's is refused", sp("wcsnd pl1000 735602958"), nil)
is("sound line: no id", sp("wcsnd pl5000 x"), nil)
-- the zone line
local zf, zp = coop8_carry_zone_format, coop8_carry_zone_parse
if not (zf and zp) then return "TCH FAIL no zone line functions" end
is("zone line", zf(-1.94, -499.02, 5.31), "wfussed -1.9 -499.0 5.3")
local x, y, z = zp("wfussed -1.9 -499.0 5.3")
is("zone line read", string.format("%.1f %.1f %.1f", x or 0, y or 0, z or 0), "-1.9 -499.0 5.3")
is("zone line: another line", zp("wcsnd pl5000 1"), nil)
return "TCH " .. (#bad == 0 and "PASS" or "FAIL") .. " " .. (n - #bad) .. "/" .. n .. (#bad > 0 and (": " .. table.concat(bad, "; ")) or "")
