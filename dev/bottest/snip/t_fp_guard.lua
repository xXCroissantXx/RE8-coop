-- t_fp_guard.lua (dev test): a first-person block is sent the way a third-person one is (an arm pose, bank type 0),
-- and weaponless whole-body clips keep their renumbering. Pure decision function: any game state.
local W = coop8_weapons
if not W or not W.fp_decide then return "FAIL coop8_weapons.fp_decide missing" end
local out, bad = {}, 0
local function check(name, bt, id, speed, want_pose, want_legs, want_lbt)
    local pose, legs, lbt = W.fp_decide(bt, id, name, speed)
    local ok = pose == want_pose and legs == want_legs and lbt == want_lbt
    if not ok then bad = bad + 1 end
    out[#out + 1] = string.format("%s fp_decide(%d,%d,%s,%.1f) = %s,%s (want %s,%s)", ok and "PASS" or "FAIL", bt, id, tostring(name), speed,
        tostring(pose), tostring(legs), tostring(want_pose), tostring(want_legs))
end
check(nil, 0, 2311, 0, "2311 0", nil)      -- GuardLoop (blend node): arm pose like third person
check(nil, 0, 2300, 0, "2311 0", nil)      -- General_501_Guard_Loop
check(nil, 0, 2305, 0, "2311 0", nil)      -- Guard_Start
check(nil, 0, 2301, 1.0, "2301 0", nil)    -- Guard_Walk_Loop -> GuardMove
check(nil, 0, 490, 0, "-", 492)            -- ClimbOver renumbered
check(nil, 0, 9030, 0, "-", nil)           -- no third-person clip
check("ch01_0000_Handgun_051_Aim_Loop", 100, 2100, 0, "2101 100", nil)
check("ch01_0000_Handgun_051_Aim_Loop", 100, 2100, 1.0, "2130 100", nil)
-- knife (bots A / B 2026-11-29, both modes recorded): third person sends a stab as AimAttackC 2152, slashes as
-- MeleeAttackL 2150 / MeleeAttackR 2151, on the arms and the legs; the aim as 2100 -> 2101 -> 2102
check("ch01_0000_Knife_150_PoseAttack", 30, 2407, 0, "2152 30", 2152, 30)  -- the stab (right click held, attack)
check("ch01_0000_MeleeAttackL", 30, 2400, 0, "2150 30", 2150, 30)          -- slash, left
check("ch01_0000_MeleeAttackR", 30, 2401, 0, "2151 30", 2151, 30)          -- slash, right
check("ch01_0000_Knife_100_Attack_L", 30, 2440, 0, "2150 30", 2150, 30)
check("ch01_0000_Knife_104_Attack_R_Down", 30, 2446, 0, "2151 30", 2151, 30)
-- "Attack_L" / "AttackL" as a whole word only (review M13): a name like "Attack_Low" is no left slash
check("ch01_0000_Knife_105_Attack_Low", 30, 2447, 0, "2151 30", 2151, 30)
check("ch01_0000_MeleeAttackLow", 30, 2448, 0, "2151 30", 2151, 30)
check("ch01_0000_MeleeAttackL_02", 30, 2449, 0, "2150 30", 2150, 30)
check("ch01_0000_Knife_050_Pose_Start", 30, 2205, 0, "2100 30", nil)
check("ch01_0000_Knife_051_Pose_Loop", 30, 2200, 0, "2101 30", nil)
check("ch01_0000_Knife_053_Pose_End", 30, 2208, 0, "2102 30", nil)
check("ch01_0000_Handgun_100_AimShoot", 100, 2400, 0, "2153 100", nil)
-- first person's live layer-1 clips (bot B, 2026-11-29): 2420-2423 and 2500
check("ch01_0000_Handgun_Idle", 100, 2420, 0, "2001 100", nil)
check("ch01_0000_Handgun_Aim", 100, 2421, 0, "2101 100", nil)
check("ch01_0000_Handgun_Aim", 100, 2421, 1.0, "2130 100", nil)
check("ch01_0000_Handgun_AimShoot", 100, 2422, 0, "2153 100", nil)
check("ch01_0000_Handgun_Guard", 100, 2423, 0, "2200 100", nil)
check("ch01_0000_Reload", 100, 2500, 0, "2170 100", nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
