-- read-only: every weapon sound container loaded, by object name, with its folder and whether it's active
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = scene:call("findComponents(System.Type)", sdk.typeof("app.WwiseContainerApp")):get_elements()
local o = {}
for _, c in ipairs(arr) do
  local go = c:call("get_GameObject")
  local n = go:call("get_Name")
  if n:find("^ri") or n:find("^wp") or n:find("Inventory") then
    local f = go:call("get_Folder")
    o[#o+1] = n .. " draw=" .. tostring(go:call("get_DrawSelf")) .. " update=" .. tostring(go:call("get_UpdateSelf")) .. " enabled=" .. tostring(c:call("get_Enabled")) .. " folder=" .. tostring(f and f:call("get_Name"))
  end
end
table.sort(o)
return #arr .. " containers\n" .. table.concat(o, "\n")
