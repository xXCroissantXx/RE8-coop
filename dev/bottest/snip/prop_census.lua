-- prop_census.lua (dev only, read-only): every set model (sm<digits>_...) with a behaviour tree: id and current
-- state of each of its trees; plus whether the mod already shares it (story-set/checked or interactable).
-- Writes reframework/data/coop8_prop_census.txt: "<id>\t<tree0 state>|<tree1 state>...\t<shared: story|inter|->"
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local shared = coop8_gimmick_states and coop8_gimmick_states() or {}
local inter = coop8_gimmicks and coop8_gimmicks.inter or {}
local out, n = {}, 0
for _, bt in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):get_elements()) do
  pcall(function()
    local go = bt:call("get_GameObject")
    local name = go:call("get_Name")
    if not name:match("^sm%d+_") then return end
    local p = go:call("get_Transform"):call("get_Position")
    local id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)
    local nt = bt:call("getTreeCount") or 0
    local st = {}
    for i = 0, nt - 1 do st[#st + 1] = tostring(safe(bt.call, bt, "getCurrentNodeName", i)) end
    local tag = inter[id] and "inter" or (shared[id] and "story" or "-")
    out[#out + 1] = id .. "\t" .. table.concat(st, "|") .. "\t" .. tag
    n = n + 1
  end)
end
table.sort(out)
fs.write("coop8_prop_census.txt", table.concat(out, "\n") .. "\n")
return n .. " props with trees"
