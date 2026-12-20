-- t_keydoor.lua (dev test, playtest 2026-12-19: "theres a soft lock at the maroon ring door my friend hits it and is
-- able to go through but I cant and then it closed and I couldn't interact"). A key door (sm81_083_JewelryDoor_00_
-- DoorItemKeyLock_KeyLock, castle) has a main switch, its set model's own tree: Off while locked, End once its key was
-- used. The friend's unlock (DoorBehavior.SetInnerLock) reached this game, the main switch stayed Off, and Off keeps both
-- of the door's press points (InteractFront / InteractBehind, drawn = pressable) off: the door couldn't be used here,
-- and the key was gone from both bags. Bot B (castle, slot 4): End drew InteractBehind again.
--   1. the sender's rule (coop8_gimmicks_keydoor_send): only a change to End seen here, not one the friend's caused
--   2. the friend's "keydoor <id>" on a fresh door here: within 5 s its switch is End, it is unlocked, a press point on
--   running ...  ->  TKD.result
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
TKD = { result = nil }
local bad = {}
-- 1. the rule
if not coop8_gimmicks_keydoor_send then TKD.result = "FAIL no coop8_gimmicks_keydoor_send" return "done" end
local cases = {
    { "Off", "End", false, true, true },  -- ours: Off -> End, settled: send
    { "On", "End", false, true, true },
    { nil, "End", false, true, false },   -- first look (a load): not a change
    { "End", "End", false, true, false },
    { "Off", "End", true, true, false },  -- the friend's, applied here: not sent back
    { "Off", "End", false, false, false }, -- not settled (a load)
    { "Off", "On", false, true, false },
}
for i, c in ipairs(cases) do
    local got = coop8_gimmicks_keydoor_send(c[1], c[2], c[3], c[4]) == true
    if got ~= c[5] then bad[#bad + 1] = "case " .. i .. " " .. tostring(c[1]) .. "->" .. c[2] .. " got " .. tostring(got) end
end
-- 2. the friend's, on the real door
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local root = scene and safe(scene.call, scene, "findGameObject(System.String)", "sm81_083_JewelryDoor_00_DoorItemKeyLock_KeyLock")
if not root then TKD.result = "SKIP: not at the castle's ring door (load castle slot 4)" return "done" end
local bt = root:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
local db = root:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior"))
if bt:call("getCurrentNodeName", 0) ~= "Off" then TKD.result = "SKIP: the ring door isn't fresh here (reload castle slot 4)" return "done" end
local p = root:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", root:call("get_Name"), p.x, p.y, p.z)
local function behind()
    local c = root:call("get_Transform"):call("get_Child")
    while c do
        local go = c:call("get_GameObject")
        if go:call("get_Name") == "InteractBehind" then return go:call("get_DrawSelf") end
        c = c:call("get_Next")
    end
end
for _, h in ipairs(coop8_event_handlers) do pcall(h, "keydoor " .. id) end
local t0, g = os.clock(), {}
TKD.g = g
re.on_frame(function()
    if TKD.g ~= g or TKD.result then return end
    local st, locked, pb = bt:call("getCurrentNodeName", 0), safe(db.call, db, "IsLocked"), behind()
    if st == "End" and locked == false and pb == true then
        TKD.result = (#bad > 0 and "FAIL " .. table.concat(bad, "; ") .. "; " or "PASS " .. #cases .. " cases; ")
            .. string.format("door End, unlocked, press point on in %.1f s", os.clock() - t0)
    elseif os.clock() - t0 > 5 then
        bad[#bad + 1] = "after 5 s: switch " .. tostring(st) .. ", locked " .. tostring(locked) .. ", press point " .. tostring(pb)
        TKD.result = "FAIL " .. table.concat(bad, "; ")
    end
end)
return "running ..."
