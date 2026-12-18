-- t_ev_seq.lua (rule test, any copy, audit 2026-12-18): the first event id of a game run always grows with the clock.
-- Up to v0.5.16 it was (os.time() % 1000000) * 1000, which starts again from 0 every 11.57 days; CoopNet took the
-- highest id in the file the last run left as "sent", so in the first run after such a moment every event was skipped.
local f = coop8_ev_first_seq
if not f then return "FAIL coop8_ev_first_seq missing (the first id isn't a function of the clock)" end
local bad = {}
local function ok(c, what) if not c then bad[#bad + 1] = what end end
-- the moments the old number started over: 1796000000 (2026-11-30), 1797000000 (2026-12-11), 1798000000 (2026-12-23)
for _, t in ipairs({ 1796000000, 1797000000, 1798000000, 2000000000 }) do
    ok(f(t) > f(t - 1), "starts over at " .. t)
    ok(f(t - 1) + 100000 < f(t + 200), "a run 200 s after " .. t .. " isn't above a run before it with 100000 events")
end
ok(f(os.time()) > 999999999999, "below the highest id an older version could have left in the file")
ok(math.type(f(os.time())) == "integer" and tostring(f(1796000000)) == "1796000000000", "not written as a whole number: " .. tostring(f(1796000000)))
ok(math.type(f(1796000000.0)) == "integer", "a float clock gives a float id")
ok(coop8_ev_out and math.type(coop8_ev_out.seq) == "integer", "this run's count isn't a whole number")
return #bad == 0 and "PASS the first event id grows with the clock (4 start-over moments)" or ("FAIL " .. table.concat(bad, "; "))
