-- load_nokeys.lua (bot harness, dev only): from the main menu, load the latest save and get into the game with NO
-- key presses (safe while the owner plays). LOAD_TPS = true / false before running picks third / first person
-- (through GameRecordManager's record; nil: as it is). LOAD_SLOT = n loads save slot n instead of the latest.
--   1. SaveLoadHelper.StartLoadAuto + SceneTransitionManager.requestLoadGameJump (no "Load saved data?" dialog);
--   2. the "press F to continue" screen: the game asks GUIManager.isInputRequested(<confirm hash>, GUISceneLoading)
--      each frame; while that screen is up (loading screen drawn, transition at MainLoopNo 12) the answer is true
--      once. Confirm hash 3786011693 (the main menu's Enter, logged 2026-11-29). The hashes the loading screen asks
--      for are logged in bot.nk.asked.
-- Progress: bot.nk.log, also coop8_load.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local CONFIRM = 3786011693
local H = sdk.find_type_definition("app.SaveLoadHelper")
local function st(td, name, ...) local m = td:get_method(name) return m and m:call(nil, ...) end
local NK = { t0 = os.clock(), phase = "load", log = {}, asked = {}, answered = 0 }
bot.nk = NK
local function say(s) NK.log[#NK.log + 1] = string.format("%.1f %s", os.clock() - NK.t0, s) fs.write("coop8_load.txt", table.concat(NK.log, "\n") .. "\nphase=" .. NK.phase) end

if not bot.nk_hooked then
    bot.nk_hooked = true
    local td = sdk.find_type_definition("app.GUIManager")
    for _, m in ipairs(td:get_methods()) do
        if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
            sdk.hook(m, function(args)
                local s = thread.get_hook_storage()
                s.h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                s.d = args[4]
            end, function(ret)
                local ok, r = pcall(function()
                    local n = bot.nk
                    if not n or n.phase ~= "fscreen" then return nil end
                    local s = thread.get_hook_storage()
                    local o = s.d and sdk.to_managed_object(s.d)
                    local tn = o and o:get_type_definition():get_full_name() or "?"
                    if tn ~= "app.GUISceneLoading" then return nil end
                    n.asked[s.h] = (n.asked[s.h] or 0) + 1
                    if s.h == CONFIRM and n.want_confirm then
                        n.want_confirm = false
                        n.answered = n.answered + 1
                        return sdk.to_ptr(1)
                    end
                    return nil
                end)
                if ok and r then return r end
                return ret
            end)
        end
    end
end

local function fscreen()
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUISceneLoading"))
    local drawn = false
    for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
        local go = safe(c.call, c, "get_GameObject")
        if go and safe(go.call, go, "get_DrawSelf") then drawn = true end
    end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return drawn and safe(stm.call, stm, "get_isRunningTransition") == true and safe(stm.get_field, stm, "MainLoopNo") == 12
end

local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local grm = sdk.get_managed_singleton("app.GameRecordManager")
if LOAD_TPS ~= nil then
    pcall(stm.call, stm, "set_isBootTPSModeFlg", LOAD_TPS)
    if grm then pcall(grm.call, grm, "setTPSMode", LOAD_TPS) end
end
if LOAD_SLOT then      -- a given save slot (StartLoadAuto(requestObj, loadSlotIndex))
    say("StartLoadAuto slot " .. LOAD_SLOT .. " ok=" .. tostring(pcall(st, H, "StartLoadAuto(System.Object, System.Int32)", nil, LOAD_SLOT)))
else
    say("StartLoadAuto ok=" .. tostring(pcall(st, H, "StartLoadAuto(System.Object)", nil)))
end
re.on_frame(function()
    if bot.nk ~= NK or NK.phase == "done" then return end
    local now = os.clock()
    if NK.phase == "load" then
        if not safe(st, H, "IsNowLoad") and now - NK.t0 > 1.0 then
            if LOAD_TPS ~= nil then
                pcall(stm.call, stm, "set_isBootTPSModeFlg", LOAD_TPS)
                if grm then pcall(grm.call, grm, "setTPSMode", LOAD_TPS) end
            end
            -- The jump's argument is false, as the main menu's own Continue passes it: the view comes from the record set
            -- above. (Before 2026-11-30 it was LOAD_TPS, "third person": true skipped the "press F" screen and left a
            -- third-person load on a black screen, bot A slot 3; with false it came in third person, drawn.)
            -- LOAD_JUMP_ARG = true / false overrides it.
            local jarg = LOAD_JUMP_ARG
            if jarg == nil then jarg = false end
            say("requestLoadGameJump(" .. tostring(jarg) .. ") ok=" .. tostring(pcall(stm.call, stm, "requestLoadGameJump", jarg)))
            NK.phase, NK.t1 = "fscreen", now
            fs.write("coop8_load.txt", table.concat(NK.log, "\n") .. "\nphase=" .. NK.phase)
        end
    elseif NK.phase == "fscreen" then
        if fscreen() then
            if not NK.f_t then NK.f_t = now say("continue screen up") end
            if now - NK.f_t > 1.5 and now - (NK.ask_t or 0) > 2.0 then NK.ask_t = now NK.want_confirm = true end
        elseif NK.f_t and safe(stm.call, stm, "get_isRunningTransition") == false then
            local h = {}
            for k, v in pairs(NK.asked) do h[#h + 1] = k .. "x" .. v end
            NK.phase = "done"
            say("in the game; confirms answered " .. NK.answered .. "; screen asked " .. table.concat(h, " ") ..
                "; tps=" .. tostring(safe(function() return sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode"):call(nil) end)))
        elseif now - NK.t1 > 240 then
            NK.phase = "done"
            say("timed out")
        end
    end
end)
return "loading"
