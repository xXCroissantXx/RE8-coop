-- t_drop_cancel.lua (dev test): a ground drop that doesn't come out is taken back before the item goes to the bag
-- (review 2026-11-30: left waiting, the drop slot was held for good and could still put the item down later, a second
-- copy). Handgun ammo isn't in the village start's drop pool, so asked for there it never comes out; the pool check is
-- skipped for this one (coop8_items_test_force_ground). Wants: "got", then within 7 s the final "bag" with the ammo
-- in our bag, and no drop slot (ItemSpawnInfo_EmDrop_NN) still waiting with handgun ammo near the spot.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_items_drops and coop8_items_chapter) then return "FAIL: no drop functions" end
local AMMO = 1179972000
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
local function total()
    return sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory"):call("getTotalStackSize", AMMO, true, false)
end
local function waiting_slots(at)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local n = 0
    for _, s in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.Spawn.ItemSpawnInfo")):get_elements()) do
        local go = s:call("get_GameObject")
        local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
        if go:call("get_Name"):find("_EmDrop_") and safe(s.get_field, s, "RequestDropItemID") == AMMO and safe(s.call, s, "get_isReserveSpawn") == true
            and p and (p.x - at.x) ^ 2 + (p.z - at.z) ^ 2 < 1.0 then n = n + 1 end
    end
    return n
end
local tr = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"):call("get_Transform")
local pos, q = tr:call("get_Position"), tr:call("get_Rotation")
local fx, fz = 2 * (q.x * q.z + q.w * q.y), 1 - 2 * (q.x * q.x + q.y * q.y)
local l = math.sqrt(fx * fx + fz * fz)
local at = { x = pos.x + fx / l * 1.3, y = pos.y + 0.05, z = pos.z + fz / l * 1.3 }
local tok = string.format("%x", math.random(0x1000000, 0xFFFFFFF)) .. "c1"
local ME = { t0 = os.clock(), sent = {}, before = total() }
TDC = ME
local orig = coop8_send_event
coop8_send_event = function(t)
    if type(t) == "string" and t:find("^idropok " .. tok) then ME.sent[#ME.sent + 1] = t end
    return orig(t)
end
coop8_items_test_force_ground = true
deliver(string.format("idrop %s %d 4 %.2f %.2f %.2f %s", tok, AMMO, at.x, at.y, at.z, coop8_items_chapter()))
re.on_frame(function()
    if TDC ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if t > 1.0 and ME.asked == nil then ME.asked = waiting_slots(at) end         -- the request was made and waits
    if t < 7.0 then return end
    coop8_items_test_force_ground = nil
    if coop8_send_event ~= orig then coop8_send_event = orig end
    local left = waiting_slots(at)
    local got_bag = total() - ME.before
    local s = table.concat(ME.sent, ",")
    local ok = ME.asked == 1 and left == 0 and got_bag == 4 and s == ("idropok " .. tok .. " got,idropok " .. tok .. " bag")
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" slot waiting after the ask: %s (want 1), still waiting: %d (want 0); bag %+d (want +4); answers: %s",
        tostring(ME.asked), left, got_bag, s)
end)
return "running 7 s"
