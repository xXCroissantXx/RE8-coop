-- t_posec_finite.lua (dev test, audit 2026-12-18, A8): a pose line's hip numbers must be finite and sane (1e999 is
-- inf to tonumber; a NaN never equals itself): such a line is dropped, not put on the friend's body.
local f = coop8_ghost_fin
if not f then return "FAIL coop8_ghost_fin missing" end
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
want("1.5", f("1.5"), 1.5)
want("-30", f("-30"), -30)
want("1e999", f("1e999"), nil)
want("-1e999", f("-1e999"), nil)
want("nan", f("nan"), nil)
want("0/0", f(0 / 0), nil)
want("2e6 (off any map)", f("2e6"), nil)
want("text", f("abc"), nil)
return #bad == 0 and "PASS 8 cases" or ("FAIL " .. table.concat(bad, "; "))
