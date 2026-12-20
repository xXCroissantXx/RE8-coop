-- t_lobby_auto_new.lua (dev test, owner 2026-12-20): a host's New Game takes the guests in at once, on the host's
-- difficulty and view. The start's middle field "d<difficulty>v<t|f>" (coop8_lobby.lua); "-" from an older host.
if not (coop8_lobby_new_field and coop8_lobby_new_params) then return "FAIL coop8_lobby_new_field / _params missing" end
local bad, n = {}, 0
local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local f, p = coop8_lobby_new_field, coop8_lobby_new_params
check("Standard, first person", f(1948795948, false), "d1948795948vf")
check("Hardcore, third person", f(4054003385, true), "d4054003385vt")
check("no difficulty read", f(nil, true), "-")
check("no view read", f(1948795948, nil), "-")
check("zero", f(0, false), "-")
local q = p("d4054003385vt")
check("read back: difficulty", q and q.diff, 4054003385)
check("read back: view", q and q.tps, true)
q = p("d2081395632vf")
check("read back first person", q and q.tps, false)
check("an older host's -", p("-"), nil)
check("rubbish", p("dxvq"), nil)
check("too big", p("d99999999999vt"), nil)
check("nil", p(nil), nil)
local way = coop8_lobby_guest_way
check("new with the host's settings, a save", way("new", true, false, { diff = 1, tps = false }), "auto_new")
check("new with the host's settings, no save", way("new", false, true, { diff = 1, tps = false }), "auto_new")
check("new from an older host, a save", way("new", true, false, nil), "ask_new")
check("a continue keeps its way", way("continue", true, false, nil), "continue")
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
