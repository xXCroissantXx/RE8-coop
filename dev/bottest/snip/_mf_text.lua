local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = scene:call("findComponents(System.Type)", sdk.typeof("app.GUIMainMenu")):get_elements()[1]
local sl = m:call("get_scrollList")
local e = sl:call("get_Items"):get_elements()[7]
local c = e:call("get_Child") local txt
while c do if c:call("get_Name") == "m_name" then txt = c end c = c:call("get_Next") end
local ms = {}
for _, mt in ipairs(txt:get_type_definition():get_methods()) do local n = mt:get_name() if n:find("Message") or n:find("Text") then ms[#ms+1] = n end end
local ok = pcall(txt.call, txt, "set_Message", "Co-op")
MF_TXT = txt
return "elem " .. e:call("get_Name") .. " set=" .. tostring(ok) .. " msg=" .. tostring(txt:call("get_Message")) .. " | Text methods: " .. table.concat(ms, " ")
