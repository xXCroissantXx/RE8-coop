-- lap_state.lua (dev, read-only): the screens really showing (drawn and enabled), in play?, the slot loaded, the questions so far
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local WATCH = { GUIDifficulty = true, GUIMainMenu = true, GUISceneLoading = true, GUIPlayerCameraType = true, GUITitle = true, GUIDialog = true, GUISaveLoad = true }
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = safe(sc.call, sc, "findComponents(System.Type)", sdk.typeof("via.gui.GUI"))
local shown, seen = {}, {}
for _, g in ipairs(arr and safe(coop8_elements, arr) or {}) do
    local go = safe(g.call, g, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    if name and WATCH[name] and not seen[name] and safe(go.call, go, "get_DrawSelf") == true and safe(g.call, g, "get_Enabled") == true then
        seen[name] = true
        shown[#shown + 1] = name:sub(4)
    end
end
table.sort(shown)
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local mgo = safe(sc.call, sc, "findGameObject(System.String)", "GUIMainMenu")
local mm = mgo and safe(mgo.call, mgo, "getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local lap = mm and safe(mm.get_field, mm, "<isLapNewGame>k__BackingField")
local slot = safe(function() return sdk.get_managed_singleton("app.SaveLoadManager"):get_field("<slotIndex>k__BackingField") end)
return (#shown > 0 and table.concat(shown, "+") or "-") .. " play=" .. tostring(coop8_in_play() == true) .. " slot=" .. tostring(slot)
    .. " menuLap=" .. tostring(lap) .. " moving=" .. tostring(stm:call("get_isRunningTransition")) .. " asked=" .. (LAPT and #LAPT.log or 0)
