-- dev only: knife the live crate at spot CK_ID for real (bot_fight's test target: camera on it, Attack pressed),
-- until its tree says Broken or 12 s pass; logs the node changes and what the mod sent (CK global)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local ID = CK_ID
local live
for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")):get_elements()) do
    local go = c:call("get_GameObject")
    local p = go:call("get_Transform"):call("get_Position")
    if string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == ID and go:call("get_UpdateSelf") then
        live = { go = go, bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")), p = p }
    end
end
if not live then return "no live crate at " .. ID end
local ME = { t0 = os.clock(), log = {}, sent = {} }
CK = ME
local orig = coop8_send_event
coop8_send_event = function(t) if t:find("^crate ") then ME.sent[#ME.sent + 1] = t end return orig(t) end
local F = _G.BOT_FIGHT
F.test = { live.p.x, live.p.y + 0.35, live.p.z }
F.on = true
re.on_frame(function()
    if CK ~= ME or ME.done then return end
    local t = os.clock() - ME.t0
    local node = tostring(safe(live.bt.call, live.bt, "getCurrentNodeName", 0))
    if node ~= ME.last then ME.last = node ME.log[#ME.log + 1] = string.format("%.2f %s (%s)", t, node, tostring(F.state)) end
    if node == "Broken" and not ME.broke_t then ME.broke_t = t F.on = false F.test = nil end
    if t > 12 or (ME.broke_t and t > ME.broke_t + 2) then
        ME.done = true
        F.on = false F.test = nil
        coop8_send_event = orig
    end
end)
return "knifing " .. ID
