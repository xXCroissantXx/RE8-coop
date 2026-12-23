-- _marks.lua (dev only): saved props whose resting state is marked for the save by ANOTHER state's action (app.PropsSaveStateMarkerAction):
-- set straight to that state, such a prop looks right and is saved as untouched (Rose's altar, 2026-12-23)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local kinds, all, odd = {}, 0, 0
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave")))) do pcall(function()
    local g = c:call("get_GameObject") local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if not bt or (bt:call("getTreeCount") or 0) == 0 then return end
    all = all + 1
    local own, by = {}, {}
    for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
        for _, x in ipairs(safe(nd.get_actions, nd) or {}) do
            if x:get_type_definition():get_full_name() == "app.PropsSaveStateMarkerAction" then
                local to, me = tostring(x:get_field("EndStateName")), tostring(nd:get_name())
                if to == me then own[to] = true else by[to] = (by[to] and by[to] .. "," or "") .. me end
            end
        end
    end
    local l = {}
    for to, from in pairs(by) do if not own[to] then l[#l + 1] = to .. "<-" .. from end end
    if #l > 0 then odd = odd + 1 table.sort(l) local k = g:call("get_Name"):gsub("_%d+$", "") .. ": " .. table.concat(l, " ") kinds[k] = (kinds[k] or 0) + 1 end
end) end
local o = {}
for k, n in pairs(kinds) do o[#o + 1] = n .. "x " .. k end
table.sort(o)
return odd .. " of " .. all .. " saved props\n" .. table.concat(o, "\n")
