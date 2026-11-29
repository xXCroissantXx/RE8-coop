-- t_crouch_live.lua (dev test, bot crouched): the crouch flag sent with the body samples comes from the game's own
-- crouch state (PlayerHandTouch.isPlayerCrouch), so a first-person player crouching with a weapon (no crouch clip
-- plays: L0 = 0, L1 = 2420, bot B 2026-11-29) is seen crouched.
if not coop8_ghost_crouching then return "FAIL coop8_ghost_crouching missing" end
local ht = B.player():call("getComponent(System.Type)", sdk.typeof("app.PlayerHandTouch"))
local game = ht and ht:call("isPlayerCrouch")
local got = coop8_ghost_crouching(B.player())
return string.format("%s game says crouched=%s, the mod says %s", (got == game) and "PASS" or "FAIL", tostring(game), tostring(got))
