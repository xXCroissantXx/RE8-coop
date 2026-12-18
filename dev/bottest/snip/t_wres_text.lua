-- t_wres_text.lua (dev test, audit 2026-12-18, A15): what the weapon lines carry must fit what the friend's game
-- reads: an empty path (DataContainerPath "") made two spaces and the whole wres line was dropped; a tiny blend
-- printed by %g as "1e-05" didn't match the blend's number pattern.
local w, b = coop8_weapons_word, coop8_weapons_frames
if not (w and b) then return "FAIL coop8_weapons_word / coop8_weapons_frames missing" end
local bad = {}
local function want(what, got, x) if got ~= x then bad[#bad + 1] = what .. ": " .. tostring(got) end end
want("empty", w(""), "-")
want("nil", w(nil), "-")
want("spaces", w("a b"), "-")
want("path", w("Effect/x.efcsv"), "Effect/x.efcsv")
want("20", b(20), "20")
want("0", b(0), "0")
want("tiny", b(0.00001), "0")
want("half", b(0.5), "0.5")
want("pattern", (b(7.25)):match("^[%d%.]+$") ~= nil, true)
return #bad == 0 and "PASS 9 cases" or ("FAIL " .. table.concat(bad, "; "))
