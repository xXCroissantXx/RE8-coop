-- _doorway_scan.lua (dev only): the folders of the chapter we are in, and the doorways to other chapters among them. DWS_OPEN = "name": that folder is loaded
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local ch = tostring(coop8_current_chapter()) local out = { "chapter " .. ch }
if DWS_OPEN then local f = scene:call("findFolder(System.String)", DWS_OPEN) out[#out + 1] = "open " .. DWS_OPEN .. " " .. tostring(f and pcall(f.call, f, "activate()")) DWS_OPEN = nil end
local n, off = 0, {}
local function walk(f, depth)
    if not f or depth > 9 then return end
    n = n + 1
    local ok, act = pcall(f.call, f, "get_Active")
    if ok and act == false then off[#off + 1] = tostring(f:call("get_Path")) end
    local c, guard = f:call("get_Child"), 0
    while c and guard < 400 do guard = guard + 1 walk(c, depth + 1) c = c:call("get_Next") end
end
local root = scene:call("findFolder(System.String)", ch) walk(root, 0)
out[#out + 1] = n .. " folders, " .. #off .. " not loaded"
for _, p in ipairs(off) do if not DWS_PAT or p:find(DWS_PAT) then out[#out + 1] = "  off " .. p end end
for _, tn in ipairs({ "app.RequestChapterJumpActionParam", "app.InGameChapterJumpTrg" }) do
    for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof(tn)))) do
        local g = c:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position") local fs_ = {}
        for _, f in ipairs(c:get_type_definition():get_fields()) do local ok, v = pcall(f.get_data, f, c) if ok and not f:is_static() and type(v) ~= "userdata" then fs_[#fs_ + 1] = f:get_name() .. "=" .. tostring(v) end end
        out[#out + 1] = string.format("TRG %s %.2f %.2f %.2f %s %s", g:call("get_Name"), p.x, p.y, p.z, tostring(g:call("get_Folder"):call("get_Path")), table.concat(fs_, " "))
    end
end
return table.concat(out, "\n")
