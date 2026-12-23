-- _gyro_fire.lua (dev only): the Gyrojet in this bot's bag loaded (nothing taken from the bag), then fired GF_N times at GF_AT
-- ({x,y,z}; nil: 12 m ahead, 2 m up). After _gyro_give.lua.
local im = sdk.get_managed_singleton("app.InventoryManager")
local items, gun = im:call("get_activeInventory"):call("get_items"), nil
for i = 0, items:call("get_Count") - 1 do local it = items:call("get_Item", i) local w = it:call("get_work") if w and w:get_field("ItemID") == 2545563073 then gun = it end end
if not gun then return "no Gyrojet" end
GF_JOB = function() pcall(gun.call, gun, "reloadNoReduceBullet(System.Int32)", 6) end
coop8_bag_jobs.gyro_fire = function() local j = GF_JOB GF_JOB = nil if j then j() end end
local t = B.player():call("get_Transform") local p, f = t:call("get_Position"), t:call("get_Rotation") * Vector3f.new(0, 0, 1)
BOT_FIGHT.on, BOT_FIGHT.shots = true, 0
BOT_FIGHT.test = GF_AT or { p.x + f.x * 12, p.y + 2, p.z + f.z * 12 }
return "loading, then firing"
