-- t_pe_noback.lua (dev test): a prop in a finished state (the crest gate on sm80_075_Gimmick_Open_PE, opened by its
-- own flow) stays there when the friend's late "Open" (its base) arrives: going back replayed the opening (the gate
-- shut and opened again) and left it on Open (bot B 2026-11-29: "Open_PE -> Open (friend's), ok=true"). Setup puts
-- the gate's motion state on Open_PE straight on its state machine (the look doesn't matter here). The state change
-- lands on the next update, so it is read 1.5 s later (TNB.result).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local fsm = gate and gate:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
if not fsm then return "SKIP: no crest gate here" end
pcall(fsm.call, fsm, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "sm80_075_Gimmick_Open_PE", 0, nil)
local ME = { t0 = os.clock() }
TNB = ME
re.on_frame(function()
    if TNB ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if t > 1.5 and not ME.fed then
        ME.fed = true
        ME.before = safe(fsm.call, fsm, "getCurrentNodeName", 0)
        for _, h in ipairs(coop8_event_handlers) do pcall(h, "fsm sm80_075_TempleGate_00_3KeyLock@2.2,-34.6,82.2 sm80_075_Gimmick_Open") end
    end
    if t > 3.0 then
        local after = safe(fsm.call, fsm, "getCurrentNodeName", 0)
        ME.result = ((ME.before == "sm80_075_Gimmick_Open_PE" and after == "sm80_075_Gimmick_Open_PE") and "PASS" or "FAIL") ..
            " gate on " .. tostring(ME.before) .. ", friend's late Open -> " .. tostring(after) .. " (want Open_PE, Open_PE)"
    end
end)
return "running 3 s"
