-- dev only, read-only: the crest gate's own colliders one by one (enabled), its motion state, its crest slots' trees,
-- the reliefs drawn, the Gimmick child's tree node
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local cols = gate:call("getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
local s = {}
for i = 0, (safe(cols.call, cols, "get_NumColliders") or 0) - 1 do
    local c = safe(cols.call, cols, "getColliders", i)
    s[#s + 1] = i .. "=" .. tostring(c and safe(c.call, c, "get_Enabled"))
end
local fsm = gate:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
local out = { "colliders (component " .. tostring(safe(cols.call, cols, "get_Enabled")) .. "): " .. table.concat(s, " "),
    "motion state: " .. tostring(fsm and safe(fsm.call, fsm, "getCurrentNodeName", 0)) }
local slots = {}
local ch = gate:call("get_Transform"):call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    local n = g:call("get_Name")
    local bt = safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if n:find("^CheckTemplateGate_ItemPos") then
        local gc = g:call("get_Transform"):call("get_Child")
        while gc do
            local gg = gc:call("get_GameObject")
            if gg:call("get_Name") == "ItemUseCheck" then
                local b = gg:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                slots[#slots + 1] = n:sub(-1) .. "=" .. tostring(b and safe(b.call, b, "getCurrentNodeName", 0))
            end
            gc = gc:call("get_Next")
        end
    elseif n:find("Relief") then slots[#slots + 1] = n:match("Relief(%u)") .. " drawn=" .. tostring(g:call("get_DrawSelf"))
    elseif bt then slots[#slots + 1] = n .. "=" .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0)) end
    ch = ch:call("get_Next")
end
out[#out + 1] = table.concat(slots, "  ")
return table.concat(out, "\n")
