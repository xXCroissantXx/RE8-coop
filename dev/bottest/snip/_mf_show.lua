-- dev only: show the main menu's spare line as "Co-op" by hand (Task 1 step 3)
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = scene:call("findComponents(System.Type)", sdk.typeof("app.GUIMainMenu")):get_elements()[1]
local sl = m:call("get_scrollList")
local e = sl:call("get_Items"):get_elements()[7]
local c = e:call("get_Child")
local txt
while c do if c:call("get_Name") == "m_name" then txt = c end c = c:call("get_Next") end
local r = {}
r[#r+1] = "setVisible " .. tostring(pcall(e.call, e, "set_Visible", true))
r[#r+1] = "setMessage " .. tostring(pcall(txt.call, txt, "set_Message", "Co-op"))
r[#r+1] = "setItemMax " .. tostring(pcall(sl.call, sl, "set_ItemMax", 7))
r[#r+1] = "setItemCount " .. tostring(pcall(sl.call, sl, "set_ItemCount", 7))
r[#r+1] = "now count=" .. tostring(sl:call("get_ItemCount")) .. " max=" .. tostring(sl:call("get_ItemMax")) .. " msg=" .. tostring(txt:call("get_Message")) .. " vis=" .. tostring(e:call("get_Visible"))
MF_TXT = txt
return table.concat(r, "; ")
