-- pm_state.lua (bot harness, read-only; t_pausemenu_input.py): the pause menu's data ids, our state, the list's count / selection, the body flag
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "GUIPause")
local pm = go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu"))
if not pm then return "no pause menu" end
local l = pm:call("getMenuData"):get_field("Items")
local NAMES = { [518296021] = "Restart", [2351073725] = "Options", [94376261] = "Controls", [1953507094] = "Photo", [3184427126] = "Quit" }
local t = {}
for i = 0, l:call("get_Count") - 1 do local h = l:call("get_Item", i):get_field("MenuItemID"):get_field("Hash") t[#t + 1] = NAMES[h] or tostring(h) end
local sl = pm:call("get_scrollList")
local D = coop8_pausemenu_data
local front = 0                              -- Options items before Restart (the pages' front ones)
for i = 0, l:call("get_Count") - 1 do
    if l:call("get_Item", i):get_field("MenuItemID"):get_field("Hash") == 518296021 then front = i break end
end
local dlg = 0
for _ = 1, 5 do                              -- (the component list reads empty now and then: read again)
    local arr = sc:call("findComponents(System.Type)", sdk.typeof("app.GUIDialog"))
    local els = arr and arr:get_elements()
    if els then
        for _, d in ipairs(els) do local g = d:call("get_GameObject") if g and g:call("get_DrawSelf") then dlg = dlg + 1 end end
        break
    end
end
return string.format("drawn=%s state=%s top=%s front=%s coop_at=%s count=%s sel=%s body=%s dialogs=%d scroll=%s cursor=%s data=%s",
    tostring(go:call("get_DrawSelf")), coop8_pausemenu_state(), (tostring(coop8_pausemenu_top() and coop8_pausemenu_top().title):gsub(" ", "_")),
    tostring(front), tostring(D.coop_at), tostring(sl:call("get_ItemCount")), tostring(sl:call("get_SelectedIndex")),
    tostring(coop8_ghost_show), dlg, tostring(sl:call("get_ScrollIndex")), tostring(sl:call("get_CursorIndex")), table.concat(t, ","))
