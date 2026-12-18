-- t_guard.lua (dev test, audit 2026-12-18, A10): the callbacks of the game's update (on_pre_application_entry) are
-- guarded whole: REFramework doesn't log their errors, and code before their own pcall could throw unseen. The guard
-- keeps an error from going out and says the first one of each callback.
local g = coop8_guard
if not g then return "FAIL coop8_guard missing" end
coop8_guard_errs = coop8_guard_errs or {}
coop8_guard_errs["t_guard test"] = nil
local ran = 0
local f = g("t_guard test", function(a) ran = ran + a error("boom") end)
local ok1 = pcall(f, 1)
local ok2 = pcall(f, 2)
local said = coop8_guard_errs["t_guard test"]
coop8_guard_errs["t_guard test"] = nil
if not (ok1 and ok2) then return "FAIL an error went out of the guard" end
if ran ~= 3 then return "FAIL the guarded function didn't run with its argument (" .. ran .. ")" end
if not (said and said:find("boom")) then return "FAIL the error wasn't kept: " .. tostring(said) end
return "PASS kept in, said once"
