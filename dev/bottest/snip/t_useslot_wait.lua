-- t_useslot_wait.lua (bot test, review 2026-11-29 I4): the friend's "useslot" waits while this game isn't settled (a
-- load, its "F to continue", a chapter change: the slot's tree takes the item out of the inventory, and inventory
-- changes then crashed the game twice) and is applied once it is. At the crest gate, US_SLOT (default "C") not placed.
--   TUW_STAGE = 1 (default): coop8_settled held at false, the friend's useslot arrives: the slot stays, it's pending
--   TUW_STAGE = 2: (still not used here) the hold is let go
--   TUW_STAGE = 3 (a second or two later): the slot has been used here (RemoveItem / Success), nothing pending
-- Prints "TUW <stage> PASS ..." / "TUW <stage> FAIL ..." / "SKIP ...".
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local stage = TUW_STAGE or 1
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
if not gate then return "SKIP: no crest gate here" end
local letter = US_SLOT or "C"
local slot
local ch = gate:call("get_Transform"):call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    local n = g:call("get_Name")
    if n == "CheckTemplateGate_ItemPos" .. letter then
        local gc = g:call("get_Transform"):call("get_Child")
        while gc do
            local gg = gc:call("get_GameObject")
            if gg:call("get_Name") == "ItemUseCheck" then slot = { bt = gg:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")), parent = n } end
            gc = gc:call("get_Next")
        end
    end
    ch = ch:call("get_Next")
end
if not slot or not slot.bt then return "SKIP: slot " .. letter .. " not found" end
local gp = gate:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f/%s", gate:call("get_Name"), gp.x, gp.y, gp.z, slot.parent)
local node = safe(slot.bt.call, slot.bt, "getCurrentNodeName", 0)
local G = coop8_gimmicks
if stage == 1 then
    if node == "Success" then return "SKIP: slot " .. letter .. " is placed in this save already" end
    TUW = { real = coop8_settled, before = node, id = id }
    coop8_settled = function() return false end
    for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, "useslot " .. id) end
    local after = safe(slot.bt.call, slot.bt, "getCurrentNodeName", 0)
    local pending = G and G.slot_pending and G.slot_pending[id] ~= nil
    local ok = after == node and pending
    return string.format("TUW 1 %s: not settled -> slot %s -> %s, pending=%s (%s)", ok and "PASS" or "FAIL", tostring(node), tostring(after), tostring(pending), id)
elseif stage == 2 then
    -- still held (not settled): the friend's crest must not have been used here yet
    local held = node ~= "RemoveItem" and node ~= "Success"
    if TUW and TUW.real then coop8_settled = TUW.real end
    return string.format("TUW 2 %s: while not settled the slot stayed %s; released", held and "PASS" or "FAIL", tostring(node))
else
    local pending = G and G.slot_pending and G.slot_pending[id] ~= nil
    local ok = (node == "RemoveItem" or node == "Success") and not pending
    return string.format("TUW 3 %s: settled -> slot %s, pending=%s", ok and "PASS" or "FAIL", tostring(node), tostring(pending))
end
