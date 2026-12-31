-- _bomb_mine.lua (dev only): as if our player threw / laid BOOM_K: a spare one taken from the stock as the game does it, armed 3 m before the player, going off in BOOM_FUSE s
local m = sdk.get_managed_singleton("app.ShellManager") local a = m:get_field(BOOM_K):call(BOOM_POP or "getItem")
local me = B.player() local t = me:call("get_Transform") local f = t:call("get_Rotation") * Vector3f.new(0, 0, 1) local p = t:call("get_Position")
local q = Vector3f.new(p.x + f.x * 3, p.y + (BOOM_UP or 0.4), p.z + f.z * 3)
a:call("activateBomb", q, Quaternion.new(1, 0, 0, 0), me, me, BOOM_FUSE or 2.0, 0)
return string.format("%.2f %.2f %.2f", q.x, q.y, q.z)
