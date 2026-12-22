-- t_fp_slots.lua (dev test, owner 2026-12-21: "make sure third person animations are always played on the friends body
-- even if they are playing in first person"). Every weapon clip of first person's lists was put through the name ->
-- third-person slot table against third person's lists (both catalogues, bank 0, 2026-12-21). What had no third-person
-- clip to show:
--   * a shell-by-shell reload (revolvers 102 / 104 / 160, pump shotguns 115 / 116: Reload_Start / _Loop / _End) went
--     out as 2170, the magazine reload - and lists 104 and 160 have no 2170 at all: no reload shown. Third person's
--     slots are 2171 / 2172 / 2173 (ReloadRevolverStart..., ReloadRepeatStart...), in all five lists;
--   * a thrown explosive (list 200: Throwbomb_100_Throw, Throwbomb_111_Attack_R_Arm) had no slot, or 2153, which that
--     list doesn't have. Third person's is 2190 ThrowBomb;
--   * the knife's grip change and the launcher's ammunition change (ChangeMode, Change_Bullet): third person's 2115.
-- A mine being set (list 210) has no third-person clip at all: nothing is sent, as before.
local d = coop8_weapons and coop8_weapons.fp_decide
if not d then return "FAIL coop8_weapons.fp_decide missing" end
local bad, n = {}, 0
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. w .. ")" end end
want("pump shotgun reload start", (d(115, 2511, "ch01_0000_ShotgunP_200_Reload_Start", 0)), "2171 115")
want("pump shotgun reload loop", (d(115, 2512, "ch01_0000_ShotgunP_201_Reload_Loop", 0)), "2172 115")
want("pump shotgun reload end", (d(115, 2513, "ch01_0000_ShotgunP_202_Reload_End", 0)), "2173 115")
want("second shotgun reload loop", (d(116, 2512, "ch01_0000_Shotgun02_Reload_Loop", 0)), "2172 116")
want("revolver reload start (no underscore)", (d(102, 2511, "ch01_0000_Revolver_ReloadStart", 0)), "2171 102")
want("revolver reload loop (no underscore)", (d(102, 2512, "ch01_0000_Revolver_ReloadLoop", 0)), "2172 102")
want("revolver reload end (no underscore)", (d(102, 2513, "ch01_0000_Revolver_ReloadEnd", 0)), "2173 102")
want("fifth handgun reload start", (d(104, 2511, "ch01_0000_Handgun05_200_Reload_Start", 0)), "2171 104")
want("second revolver reload end", (d(160, 2513, "ch01_0000_Revolver02_202_Reload_End", 0)), "2173 160")
want("a magazine reload stays", (d(100, 2500, "ch01_0000_Handgun_200_Reload", 0)), "2170 100")
want("an empty magazine reload stays", (d(100, 2501, "ch01_0000_Handgun_201_Reload_Empty", 0)), "2170 100")
want("the launcher's reload stays", (d(150, 2501, "ch01_0000_GLauncher_200_Reload", 0)), "2170 150")
want("a thrown explosive", (d(200, 2600, "ch01_0000_Throwbomb_100_Throw", 0)), "2190 200")
want("a thrown explosive, the arm", (d(200, 2572, "ch01_0000_Throwbomb_111_Attack_R_Arm", 0)), "2190 200")
want("an explosive held, standing", (d(200, 2008, "ch01_0000_Throwbomb_001_Idle_Loop", 0)), "2001 200")
want("the knife's grip change", (d(170, 2204, "ch01_0000_Knife_052_ChangeMode", 0)), "2115 170")
want("the launcher's ammunition change", (d(150, 2510, "ch01_0000_GLauncher_201_Change_Bullet", 0)), "2115 150")
want("a mine being set: nothing", (d(210, 2700, "ch01_0000_Mine_100_Set", 0)), "-")
-- what was right stays
want("handgun shot", (d(100, 2460, "ch01_0000_Handgun_110_AimShoot", 0)), "2153 100")
want("handgun aim, standing", (d(100, 2200, "ch01_0000_Handgun_011_Aim_Loop", 0)), "2101 100")
want("handgun aim, moving", (d(100, 2200, "ch01_0000_Handgun_011_Aim_Loop", 2.0)), "2130 100")
want("handgun sprint", (d(100, 2050, "ch01_0000_Handgun_024_Sprint_Loop_v0", 5.0)), "2035 100")
want("knife stab", (d(30, 2407, "ch01_0000_Knife_150_PoseAttack", 0)), "2152 30")
want("knife left slash", (d(30, 2440, "ch01_0000_Knife_100_Attack_L", 0)), "2150 30")
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
