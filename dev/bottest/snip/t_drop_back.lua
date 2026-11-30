-- t_drop_back.lua (dev test): the answers to our discards. A drop the friend sends back ("idropok <token> back": their
-- bag was full, or it isn't something they take) comes back into our bag; one they took ("bag" / "ground") doesn't.
-- One the friend never acknowledged comes back after the wait (coop8_items_test_drop_wait s of the friend being there,
-- here, instead of 90); one they acknowledged ("got") and never finished stays theirs (review 2026-11-30: a timed
-- give-back while the friend sat in a long scene gave the item to both). Our outstanding drops are put in through
-- coop8_items_drops.out as the sending code puts them; the friend (bot A) must be linked.
if not coop8_items_drops then return "FAIL: no drop state" end
if not (coop8_friend_pos and coop8_friend_pos()) then return "SKIP: the friend isn't linked (the wait only runs while they are)" end
local AMMO = 1179972000
local function total()
    local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
    return inv:call("getTotalStackSize", AMMO, true, false)
end
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
local D = coop8_items_drops
local base = string.format("%x", math.random(0x100000, 0xFFFFFF))
local now = os.clock()
for _, k in ipairs({ { "b1", 4 }, { "b2", 6 }, { "b3", 3 }, { "b4", 5 } }) do
    D.out[base .. k[1]] = { id = AMMO, n = k[2], t = now, last = now, waited = 0, got = false }
end
coop8_items_test_drop_wait = 4
local ME = { t0 = now, before = total() }
TDB = ME
deliver("idropok " .. base .. "b1 got")
deliver("idropok " .. base .. "b1 back")
deliver("idropok " .. base .. "b2 got")
deliver("idropok " .. base .. "b2 bag")
deliver("idropok " .. base .. "b4 got")
re.on_frame(function()
    if TDB ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 7.0 then return end
    coop8_items_test_drop_wait = nil
    local got = total() - ME.before
    local left = {}
    for tok in pairs(D.out) do if tok:find("^" .. base) then left[#left + 1] = tok:sub(#base + 1) end end
    D.out[base .. "b4"] = nil
    local ok = got == 4 + 3 and #left == 1 and left[1] == "b4"
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" back 4 + unacknowledged 3: bag %+d (want +7); still theirs: %s (want b4)", got, table.concat(left, ","))
end)
return "running 7 s"
