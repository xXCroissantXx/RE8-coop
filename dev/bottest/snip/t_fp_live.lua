-- t_fp_live.lua (dev test, bot in first person with a weapon in hand): the first-person reader finds the weapon
-- clip where first person plays it (layers 1 / 2, measured 2026-11-29: handgun idle 2420 on L1 and L2, L0 = 0)
-- and gives a third-person arm pose for it, so "wpose" isn't "-" while armed (playtest: 0 wpose in 2 h).
local W = coop8_weapons
if not W or not W.fp_live then return "FAIL coop8_weapons.fp_live missing" end
local go = B.player()
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local bt = mo:call("get_TargetBankType")
local l1 = mo:call("getLayer", 1)
-- (no weapon in hand: nothing to read; the owner's castle save starts with none drawn, 2026-11-30)
if bt == 0 then return "SKIP setup: no weapon in hand (bank type 0)" end
local want, legs = W.fp_live(go, mo, os.clock())
local ok = bt ~= 0 and want ~= "-" and want:match(" " .. bt .. "$") ~= nil
return string.format("%s bank type %d, L1 clip %s -> wpose '%s', legs %s (want a pose with bank type %d)",
    ok and "PASS" or "FAIL", bt, tostring(l1:call("get_MotionID")), tostring(want), tostring(legs), bt)
