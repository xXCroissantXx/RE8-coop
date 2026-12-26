-- _pm_next.lua (probe): ItemMax / count / scroll / selection and the first two rows' places; PMN = "next" / "prev" steps the list as the wheel does
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "GUIPause")
local pm = go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu"))
if not pm then return "no pause menu" end
local sl = pm:call("get_scrollList")
if PMN then local ok, e = pcall(sl.call, sl, PMN) if not ok then return "err " .. tostring(e) end PMN = nil end
local r = coop8_elements(sl:call("get_Items"))
local top = coop8_pausemenu_top()
return string.format("%s max %d count %d scroll %d sel %d cur %d row0 %.0f row1 %.0f", tostring(top and top.title), sl:call("get_ItemMax"), sl:call("get_ItemCount"),
    sl:call("get_ScrollIndex"), sl:call("get_SelectedIndex"), sl:call("get_CursorIndex"), r[1]:call("get_GlobalPosition").y, r[2]:call("get_GlobalPosition").y)
