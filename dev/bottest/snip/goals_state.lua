-- goals_state.lua (dev only): this game's role (coop8_join.lua), the goals shown now, and goals that exist here as
-- app.Objective but aren't shown. With GS_ADD = "<object name>" it shows that goal here (addObjective).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function key(g)
    local a = g and safe(g.get_field, g, "mData1")
    if not a then return nil end
    return tostring(a) .. ":" .. tostring(g:get_field("mData2")) .. ":" .. tostring(g:get_field("mData3")) .. ":" .. tostring(g:get_field("mData4L"))
end
local om = sdk.get_managed_singleton("app.ObjectiveManager")
local en = om and om:call("getEnableObjectives")
local shown = {}
for i = 0, (en and en:call("get_Count") or 0) - 1 do
    local d = en:call("get_Item", i)
    local k = key(d:get_field("MessageID"))
    if k then shown[k] = true end
end
local o = { "role=" .. tostring(coop8_join_role and coop8_join_role()) .. " host_set=" .. tostring(coop8_goals and coop8_goals.host_set ~= nil) }
local ks = {}
for k in pairs(shown) do ks[#ks + 1] = k end
o[#o + 1] = "shown: " .. (#ks > 0 and table.concat(ks, ",") or "-")
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = scene:call("findComponents(System.Type)", sdk.typeof("app.Objective"))
local others, added = {}, nil
for _, c in ipairs(arr and arr:get_elements() or {}) do
    local name = c:call("get_GameObject"):call("get_Name")
    local k = key(c:get_field("MessageID"))
    if GS_ADD and name == GS_ADD then added = pcall(c.call, c, "addObjective()") end
    if k and not shown[k] and #others < 6 then others[#others + 1] = name .. "=" .. k end
end
o[#o + 1] = "not shown: " .. table.concat(others, " ")
if GS_ADD then o[#o + 1] = "added " .. GS_ADD .. ": " .. tostring(added) end
GS_ADD = nil
return table.concat(o, "\n")
