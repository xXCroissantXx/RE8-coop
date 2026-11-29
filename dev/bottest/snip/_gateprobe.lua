-- dev only, read-only: a gimmick object's components, its behaviour tree's current node and node names
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local name = GATE_NAME or "sm80_075_TempleGate_00_3KeyLock"
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = safe(scene.call, scene, "findGameObject(System.String)", name)
if not go then return "no object " .. name end
local out = { name .. " at " .. tostring(safe(function() local p = go:call("get_Transform"):call("get_Position") return string.format("%.1f %.1f %.1f", p.x, p.y, p.z) end)) }
local comps = go:call("get_Components"):get_elements()
local cn = {}
for _, c in ipairs(comps) do cn[#cn + 1] = c:get_type_definition():get_full_name() end
out[#out + 1] = "components: " .. table.concat(cn, ", ")
local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
if bt then
    out[#out + 1] = "tree node now: " .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
    local names = {}
    for _, n in ipairs(GATE_TRY or { "NotOpen_PS", "sm80_075_Gimmick_NotOpen_PS", "sm80_075_Gimmick_Open", "sm80_075_Gimmick_Open_PE", "Open", "KeyUse", "Unlock", "Broken", "End" }) do
        if safe(bt.call, bt, "hasNode(System.String)", n) then names[#names + 1] = n end
    end
    out[#out + 1] = "has nodes: " .. table.concat(names, " ")
end
local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
local kids = {}
while ch and #kids < 25 do
    local g = ch:call("get_GameObject")
    kids[#kids + 1] = g:call("get_Name") .. (safe(g.call, g, "get_DrawSelf") and "" or "(hidden)")
    ch = safe(ch.call, ch, "get_Next")
end
out[#out + 1] = "children: " .. table.concat(kids, ", ")
return table.concat(out, "\n")
