local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = scene:call("findComponents(System.Type)", sdk.typeof("app.GUIMainMenu")):get_elements()[1]
local sl = m:call("get_scrollList")
local ok, e = pcall(m.call, m, "setupScrollList")
local els = sl:call("get_Items"):get_elements()
local t = {}
for i, it in ipairs(els) do
  local c = it:call("get_Child") local msg
  while c do if c:call("get_Name") == "m_name" then msg = c:call("get_Message") end c = c:call("get_Next") end
  t[#t+1] = (i-1) .. ":" .. tostring(it:call("get_Visible")) .. ":" .. tostring(msg)
end
return "setup ok=" .. tostring(ok) .. " " .. tostring(e) .. " count=" .. sl:call("get_ItemCount") .. " max=" .. sl:call("get_ItemMax") .. " | " .. table.concat(t, " ")
