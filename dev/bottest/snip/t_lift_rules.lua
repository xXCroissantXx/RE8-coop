-- t_lift_rules.lua (dev test, pure): a lift taken together (coop8_lift.lua)
local inside, takes = coop8_lift_inside, coop8_lift_takes
if not (inside and takes and coop8_lift_on_press) then return "FAIL coop8_lift_* missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "PASS " or "FAIL ") .. what .. ": " .. tostring(got)
end
check("in the car", inside(0.4, 0.1, -0.2), true) check("in its corner", inside(1.2, 0, 1.2), true)
check("outside its door", inside(3.2, 0.1, 0), false) check("a floor below", inside(0.2, -5, 0.2), false) check("on its roof", inside(0.2, 3.1, 0), false)
check("a friend's press, both in the car", takes("InteractCheck", true, true), true)
check("we're not in it: ours stays for us", takes("InteractCheck", false, true), false)
check("our car is under way already", takes("AllOff", true, true), false)
check("in a load", takes("InteractCheck", true, false), false)
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
