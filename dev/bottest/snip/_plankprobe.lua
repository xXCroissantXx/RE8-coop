-- dev only, read-only: a barricade's gimmick tree (current node, which of a list of node names exist) and children
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local name = PLANK_NAME or "sm83_258_WoodBaricade_00_Break"
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = safe(scene.call, scene, "findGameObject(System.String)", name)
if not go then return "no object " .. name end
local p = go:call("get_Transform"):call("get_Position")
local out = { string.format("%s at %.1f %.1f %.1f", name, p.x, p.y, p.z) }
local trees = {}
for _, t in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):get_elements()) do
    local g = t:call("get_GameObject")
    local root = g
    for _ = 1, 3 do
        if root:call("get_Name") == name then break end
        local pt = root:call("get_Transform"):call("get_Parent")
        root = pt and pt:call("get_GameObject") or root
    end
    if root:call("get_Name") == name then trees[#trees + 1] = t end
end
for _, t in ipairs(trees) do
    local has = {}
    for _, n in ipairs(PLANK_NODES or { "InteractCheck", "KickCheck", "Kick", "Break", "Broken", "BreakStart", "Destroy", "End", "Default", "Init", "DamageEnable", "Damage" }) do
        if safe(t.call, t, "hasNode(System.String)", n) then has[#has + 1] = n end
    end
    out[#out + 1] = "tree on " .. t:call("get_GameObject"):call("get_Name") .. ": now " .. tostring(safe(t.call, t, "getCurrentNodeName", 0)) .. " | has " .. table.concat(has, " ")
end
local comps = {}
for _, c in ipairs(go:call("get_Components"):get_elements()) do comps[#comps + 1] = c:get_type_definition():get_name() end
out[#out + 1] = "components: " .. table.concat(comps, ", ")
local kids = {}
local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
while ch and #kids < 20 do
    local g = ch:call("get_GameObject")
    kids[#kids + 1] = g:call("get_Name") .. (g:call("get_DrawSelf") and "" or "(hidden)")
    ch = safe(ch.call, ch, "get_Next")
end
out[#out + 1] = "children: " .. table.concat(kids, ", ")
return table.concat(out, "\n")
