-- t_crash_guards.lua (dev test, the friend's barn crashes: 2026-11-30 and 2026-12-05). Both came 0.3-0.45 s after the
-- barn's rallying lycan (c02_1_Barn_01/em1240_SpawnInfo_I_Eat, entrance "Inspire") was brought out in the friend's
-- game on the owner's word: 0.33 s after the 6th request (11-30), 0.45 s after it came out on the 5th and was taken as
-- a copy at once (12-05). Dozens of other lycans brought out that way never crashed. So:
--   1. a spawn point whose entrance rallies the others ("Inspire") is never brought out on the friend's word;
--   2. an enemy that came out here is driven as a copy only after PUPPET_SETTLE s (its entrance starts as the game's);
--   3. a finished lycan the game won't take back is put back in the pool at most FREE_MAX times (12-05: the same
--      hidden lycan, every 10 s, nine times, the last 0.7 s before the rallying one came out into its slot).
local E = coop8_enemies
local f1, f2, f3 = coop8_enemies_force_ok, coop8_enemies_can_follow, coop8_enemies_free_ok
if not (f1 and f2 and f3) then return "FAIL coop8_enemies_force_ok / can_follow / free_ok missing" end
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
want("Inspire forced", f1("Inspire"), false)
want("WindowBreakJumpIn forced", f1("WindowBreakJumpIn"), true)
want("CallFriends forced", f1("CallFriends"), true)
want("no entrance forced", f1(""), true)
want("unread entrance forced", f1(nil), true)
want("followed 0.2 s out", f2({ t0 = 10.0 }, 10.2), false)
want("followed 1.5 s out", f2({ t0 = 10.0 }, 11.5), true)
want("followed, out time unknown", f2({}, 11.5), true)
want("put back, never before", f3(nil, 100), true)
want("put back, once 12 s ago", f3({ n = 1, t = 88 }, 100), true)
want("put back, once 5 s ago", f3({ n = 1, t = 95 }, 100), false)
want("put back, twice already", f3({ n = 2, t = 50 }, 100), false)
-- and the real I_Eat spawn point, where this save has it loaded: its entrance is read as Inspire
local ieat
for id, l in pairs(E.live or {}) do if id:find("/em1240_SpawnInfo_I_Eat$") then ieat = l end end
if ieat and E.appear_of then want("I_Eat's entrance read", E.appear_of(ieat.info), "Inspire") end
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "PASS 12 cases" .. (ieat and " + I_Eat's entrance read from the game" or " (I_Eat not loaded here: not read)")
