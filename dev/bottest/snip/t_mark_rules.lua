-- t_mark_rules.lua: a prop taken over from a friend is saved in the state the game itself would save (2026-12-23)
local bad, n = {}, 0
local function want(name, got, w) n = n + 1 if tostring(got) ~= tostring(w) then bad[#bad + 1] = name .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
local M = coop8_gimmicks_mark
if not M then return "FAIL coop8_gimmicks_mark is missing" end
local names = { End = true, Opened = true }
want("a finished state the game saves", M(names, "End"), "End")
want("a state it doesn't", M(names, "SetMask"), "nil")
want("a tree without marks", M({}, "End"), "nil")
want("nothing read", M(nil, "End"), "nil")
want("no state", M(names, nil), "nil")
want("a key door at End is saved under its load state", M({ EndFromSave = true }, "End"), "EndFromSave")
want("... only when End itself isn't saved", M({ EndFromSave = true, End = true }, "End"), "End")
want("... and only at the end", M({ EndFromSave = true }, "InteractCheck"), "nil")
return #bad == 0 and "PASS " .. n or "FAIL " .. #bad .. " of " .. n .. ": " .. table.concat(bad, "; ")
