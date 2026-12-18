-- t_wep_joint.lua (dev test, audit 2026-12-18, A4): Transform.get_ParentJoint gives the joint's name as a string
-- (bots 2026-11-30); our gun's joint was read by asking that string for a name: always "R_Wep" (a gun in the left hand
-- went to the friend's right one).
local f = coop8_weapons_joint_name
if not f then return "FAIL coop8_weapons_joint_name missing" end
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) end end
want("L_Wep", f("L_Wep"), "L_Wep")
want("R_Wep", f("R_Wep"), "R_Wep")
want("nil", f(nil), "R_Wep")
want("empty", f(""), "R_Wep")
want("with a space", f("a b"), "R_Wep")
return #bad == 0 and "PASS 5 cases" or ("FAIL " .. table.concat(bad, "; "))
