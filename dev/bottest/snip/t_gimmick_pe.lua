-- t_gimmick_pe.lua (dev test): the friend's prop in a "finished" state (..._PE, e.g. the crest gate's
-- sm80_075_Gimmick_Open_PE) ends in the finished pose here: the base state plays to its end first. Jumping straight to
-- _PE restarted the gate's open clip at frame 0 (shut, its colliders with it: playtest, the owner couldn't pass).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local id = "sm80_075_TempleGate_00_3KeyLock@2.2,-34.6,82.2"
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
-- the gimmick's own tree (its node names start with the prop's number), on the gate or one of its children
local bt
for _, t in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):get_elements()) do
    local n = safe(t.call, t, "getCurrentNodeName", 0)
    if n and n:find("^sm80_075_Gimmick") then bt = t end
end
if not bt then return "FAIL setup: no sm80_075_Gimmick tree" end
local function send(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
-- reset: the closed state, straight on the tree (setup, not the code under test)
pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "sm80_075_Gimmick_NotOpen_PS", 0, nil)
local ME = { t0 = os.clock(), step = 0 }
TGP = ME
re.on_frame(function()
    if TGP ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if ME.step == 0 and t > 2 then ME.step = 1 send("fsm " .. id .. " sm80_075_Gimmick_Open_PE") end
    if t > 16 then
        local l0 = mo:call("getLayer", 0)
        local clip, fr = safe(l0.call, l0, "get_MotionID"), safe(l0.call, l0, "get_Frame") or 0
        local node = safe(bt.call, bt, "getCurrentNodeName", 0)
        ME.result = ((clip == 10 and fr >= 300) and "PASS" or "FAIL") ..
            string.format(" 14 s after 'Open_PE': clip %s frame %.0f, node %s (want clip 10 at the end, >= 300)", tostring(clip), fr, tostring(node))
    end
end)
return "running 16 s"
