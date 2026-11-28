-- Leave the game for the main menu. Tries SceneTransitionManager.requestMainMenuJump(true) (false did nothing
-- in 90 s); if a GUIPauseMenu instance exists, reports it (its onQuitDecide is the pause menu's confirm).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local out = { "requestMainMenuJump(true) ok=" .. tostring(pcall(stm.call, stm, "requestMainMenuJump", true)) }
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local pm = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIPauseMenu"))
local n = pm and (safe(pm.get_size, pm) or #(safe(pm.get_elements, pm) or {})) or 0
out[#out + 1] = "GUIPauseMenu instances: " .. tostring(n)
bot.menu = { t0 = os.clock() }
re.on_frame(function()
    local M = bot.menu
    if not M or M.done then return end
    local p = sdk.get_managed_singleton("app.PropsManager")
    local go = p and p:get_field("<Player>k__BackingField")
    local name = go and go:call("get_Name")
    local f = go and go:call("get_Folder")
    local path = f and safe(f.call, f, "get_Path")
    local el = os.clock() - M.t0
    if path == "MainMenu" or (name and name ~= "pl1000") then M.done = true fs.write("coop8_menu.txt", string.format("at the menu after %.1f s (%s, %s)", el, tostring(name), tostring(path)))
    elseif el > 60 then M.done = true fs.write("coop8_menu.txt", "still in game after 60 s (" .. tostring(path) .. ")") end
end)
return table.concat(out, "\n")
