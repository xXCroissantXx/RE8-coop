-- Bot harness: go to the main menu (if in game), switch third-person mode OFF (first person), load the autosave, jump in.
-- Candidates (typefind 2026-11-26): SceneTransitionManager.set_isBootTPSModeFlg(Boolean),
-- GameRecordManager.setTPSMode(Boolean); check UtilApp.isTPSGameMode(). Progress in coop8_load.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local H = sdk.find_type_definition("app.SaveLoadHelper")
local U = sdk.find_type_definition("app.UtilApp")
local function st(td, name, ...) local m = td:get_method(name) return m and m:call(nil, ...) end
local function player_name()
    local p = sdk.get_managed_singleton("app.PropsManager")
    local go = p and p:get_field("<Player>k__BackingField")
    return go and go:call("get_Name")
end
local function tps_now() return safe(st, U, "isTPSGameMode") end
local L = { t0 = os.clock(), phase = "to_menu", log = { "start: player=" .. tostring(player_name()) .. " isTPSGameMode=" .. tostring(tps_now()) } }
bot.load = L
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
if player_name() == "pl1000" then
    L.log[#L.log + 1] = "requestMainMenuJump ok=" .. tostring(pcall(stm.call, stm, "requestMainMenuJump", false))
else
    L.phase = "set_tps"
end
re.on_frame(function()
    if bot.load ~= L or L.phase == "done" then return end
    local now = os.clock()
    local name = player_name()
    if L.phase == "to_menu" then
        if name ~= "pl1000" and now - L.t0 > 2 then L.phase, L.t1 = "settle", now L.log[#L.log + 1] = string.format("left the game after %.1f s (player=%s)", now - L.t0, tostring(name)) end
        if now - L.t0 > 90 then L.log[#L.log + 1] = "still in game after 90 s" L.phase = "done" end
    elseif L.phase == "settle" then
        if now - L.t1 > 8 then L.phase = "set_tps" end
    elseif L.phase == "set_tps" then
        local stm2 = sdk.get_managed_singleton("app.SceneTransitionManager")
        local grm = sdk.get_managed_singleton("app.GameRecordManager")
        L.log[#L.log + 1] = "set_isBootTPSModeFlg(false) ok=" .. tostring(pcall(stm2.call, stm2, "set_isBootTPSModeFlg", false))
        L.log[#L.log + 1] = "GameRecordManager=" .. tostring(grm ~= nil) .. " setTPSMode(false) ok=" .. tostring(grm and pcall(grm.call, grm, "setTPSMode", false))
        L.log[#L.log + 1] = "isTPSGameMode now=" .. tostring(tps_now()) .. " bootFlg=" .. tostring(safe(stm2.call, stm2, "get_isBootTPSModeFlg"))
        L.log[#L.log + 1] = "StartLoadAuto ok=" .. tostring(pcall(st, H, "StartLoadAuto(System.Object)", nil))
        L.phase, L.t2 = "loading", now
    elseif L.phase == "loading" then
        if not safe(st, H, "IsNowLoad") and now - L.t2 > 1.0 then
            local stm2 = sdk.get_managed_singleton("app.SceneTransitionManager")
            local grm = sdk.get_managed_singleton("app.GameRecordManager")
            L.log[#L.log + 1] = "after load: grm.isTPSMode=" .. tostring(grm and safe(grm.call, grm, "isTPSMode")) .. " isTPSGameMode=" .. tostring(tps_now())
            pcall(stm2.call, stm2, "set_isBootTPSModeFlg", false)
            if grm then pcall(grm.call, grm, "setTPSMode", false) end
            L.log[#L.log + 1] = "reset: grm.isTPSMode=" .. tostring(grm and safe(grm.call, grm, "isTPSMode")) .. " isTPSGameMode=" .. tostring(tps_now())
            L.log[#L.log + 1] = "requestLoadGameJump ok=" .. tostring(pcall(stm2.call, stm2, "requestLoadGameJump", false))
            L.phase, L.t3 = "jumping", now
        end
    elseif L.phase == "jumping" then
        if name == "pl1000" and now - L.t3 > 3 then
            local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
            local m = safe(p.call, p, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
            local f = p:call("get_Folder")
            L.log[#L.log + 1] = string.format("in game after %.1f s: folder=%s mesh=%s isTPSGameMode=%s", now - L.t3,
                tostring(f and safe(f.call, f, "get_Path")), tostring(m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)), tostring(tps_now()))
            L.phase = "done"
        elseif now - L.t3 > 150 then
            L.log[#L.log + 1] = "no pl1000 after 150 s (player=" .. tostring(name) .. ")" L.phase = "done"
        end
    end
    fs.write("coop8_load.txt", table.concat(L.log, "\n") .. "\nphase=" .. L.phase)
end)
return table.concat(L.log, "\n")
