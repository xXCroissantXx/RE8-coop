-- t_mold_rules.lua: coop8_rose_mold_send(was, now_, applied, settled) and the world check's rule for spread mold.
local bad, out = {}, {}
local function want(n, got, w) out[#out + 1] = (got == w and "PASS " or "FAIL ") .. n .. " = " .. tostring(got) .. " (want " .. tostring(w) .. ")" if got ~= w then bad[#bad + 1] = n end end
local f = coop8_rose_mold_send
if not f then return "FAIL coop8_rose_mold_send is missing" end
want("it spreads here: sent", f(false, true, false, true), true)
want("first seen spread (a load): not sent", f(nil, true, false, true), false)
want("spread on the friend's word: not sent back", f(false, true, true, true), false)
want("still loading: not sent", f(false, true, false, false), false)
want("nothing new", f(true, true, false, true), false)
want("not spread", f(false, false, false, true), false)
local th = coop8_rose_mold_theirs
if not th then return "FAIL coop8_rose_mold_theirs is missing" end
want("spread on the friend's word just now: theirs", th(100, 103), true)
want("a minute later (after a Restart): ours to tell", th(100, 160), false)
want("never theirs", th(nil, 160), false)
local K = "app.SpreadMadTerritory.SaveData"
want("the check fixes it", coop8_check_class(K, "IsSpreaded"), "progress")
want("spread wins, theirs", coop8_check_winner("progress", K, "IsSpreaded", "0", "1", {}), "theirs")
want("spread wins, ours", coop8_check_winner("progress", K, "IsSpreaded", "1", "0", {}), "ours")
return (#bad == 0 and "PASS all" or "FAIL " .. table.concat(bad, "; ")) .. "\n" .. table.concat(out, "\n")
