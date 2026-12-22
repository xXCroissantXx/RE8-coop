-- t_check_log.lua (bot test, 2026-12-22): the world check's log. A difference is a line per field; the records only the friend's
-- game holds (another area loaded there: hundreds at once, ten lines each) are one line per kind with their number. Pure.
local f = coop8_check_log_lines
if type(f) ~= "function" then return "FAIL coop8_check_log_lines missing" end
local fix = function(_, _, field) return field == "A" and "fix" or "report" end
local got = f({
    { "k1", { kind = "Door", name = "gate", fields = { A = { "0", "1" }, B = { nil, "2" } } }, { pos = { 1, 2, 3 } } },
    { "k2", { kind = "Zone", name = "?", ours_missing = true, fields = { A = { nil, "1" }, B = { nil, "2" } } } },
    { "k3", { kind = "Zone", name = "?", ours_missing = true, fields = { A = { nil, "1" } } } },
    { "k4", { kind = "Box", name = "stored", stored = true, fields = { A = { "0", "1" } } } },
}, fix)
local want = {
    "differs Door gate@1.0,2.0,3.0 A ours=0 friend=1 -> fix",
    "differs Door gate@1.0,2.0,3.0 B ours=nil friend=2 -> report",
    "differs Box stored@?,?,? A ours=0 friend=1 -> fix",
    "differs Zone: 2 records only in the friend's game",
}
local bad = {}
for i = 1, math.max(#got, #want) do if got[i] ~= want[i] then bad[#bad + 1] = i .. ": " .. tostring(got[i]) end end
return #bad == 0 and "PASS 4" or "FAIL " .. table.concat(bad, " | ")
