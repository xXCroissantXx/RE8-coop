-- t_twin_rules.lua (dev only): two props with one name at one spot (a double gate's two bars: one on, one switched off): the one that is on is read
local n, bad = 0, {}
local function ok(what, v) n = n + 1 if not v then bad[#bad + 1] = what end end
local f = coop8_gimmicks_twin_takes
ok("the rule is there", f ~= nil)
if f then
    ok("the off one was first: the one that is on takes its place", f(1, false, 2, true) == true)
    ok("the one that is on was first: it stays", f(1, true, 2, false) == false)
    ok("both on: the first stays", f(1, true, 2, true) == false)
    ok("both off: the first stays", f(1, false, 2, false) == false)
    ok("the same object's second tree never takes it", f(1, false, 1, true) == false)
    ok("unknown (nil) isn't on", f(1, false, 2, nil) == false)
    ok("unknown (nil) isn't off", f(1, nil, 2, true) == false)
end
local w = coop8_gimmicks_known_state
ok("the second rule is there", w ~= nil)
if w then
    ok("the same object: its last state counts", w("Closed", 1, 1) == "Closed")
    ok("the other twin is read now (the open bar swung away with its door): no change of this one", w("Open", 1, 2) == nil)
    ok("seen for the first time", w(nil, nil, 1) == nil)
    ok("an object not known (read from the story's registers): as before", w("Closed", nil, 2) == "Closed" and w("Closed", 1, nil) == "Closed")
end
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
