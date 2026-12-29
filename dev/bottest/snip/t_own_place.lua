-- t_own_place.lua (ruletest: ghost): our own place, as this frame computed it, is what the friend gets; never one of another player object or an old frame
local bad, n = {}, 0
local function is(name, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = name .. ": " .. tostring(got) .. " not " .. tostring(want) end end
local o = { p = "P", q = "Q", addr = 7, at = 10.0 }
local function get(a, now, own) local p, q = coop8_ghost_own_place(own == nil and o or own, a, now) return tostring(p) .. tostring(q) end
is("this frame's", get(7, 10.01), "PQ")
is("another player object (a load, Chris)", get(8, 10.01), "nilnil")
is("an old frame's", get(7, 10.5), "nilnil")
is("a clock behind it", get(7, 9.0), "nilnil")
is("none yet", get(7, 10.0, {}), "nilnil")
is("no player", get(nil, 10.0, {}), "nilnil")
return #bad == 0 and "PASS " .. n .. " checks" or ("FAIL " .. table.concat(bad, "; "))
