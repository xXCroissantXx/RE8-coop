-- t_check_retry.lua (dev test, audit 2026-12-18, C7): a difference the world check left (a fix fight, or a fix that
-- changed nothing) stayed left while any difference remained there, even after the values changed to new ones. A
-- change of values now makes it a new difference, tried again; a record left because the object isn't shared or
-- can't be set here stays left; the fix history is kept, so a fight is left again at once.
local f = coop8_check_values_changed
if not f then return "FAIL coop8_check_values_changed missing" end
local bad = {}
local d = { gave_up = true, sig = "x", tries = { 1, 2, 3 }, fields = { open = { "0", "1" } } }
f(d, { open = { "1", "0" } })
if d.gave_up or d.sig ~= nil then bad[#bad + 1] = "fight not reopened on new values" end
if not (d.tries and #d.tries == 3) then bad[#bad + 1] = "tries not kept" end
d = { gave_up = true, fields = { open = { "0", "1" } } }
f(d, { open = { "0", "1" } })
if not d.gave_up then bad[#bad + 1] = "reopened with the same values" end
d = { skip = true, skip_retry = true, fields = { open = { "0", "1" } } }
f(d, { open = { "0", "2" } })
if d.skip then bad[#bad + 1] = "changed-nothing skip not reopened" end
d = { skip = true, fields = { open = { "0", "1" } } }
f(d, { open = { "0", "2" } })
if not d.skip then bad[#bad + 1] = "a not-shared skip was reopened" end
d = { fields = nil }
f(d, { open = { "0", "1" } })
if d.gave_up or d.skip then bad[#bad + 1] = "a new record was marked" end
return #bad == 0 and "PASS 5 cases" or ("FAIL " .. table.concat(bad, "; "))
