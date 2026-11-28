bot.load_tps = true
-- (bot.load_tps = true asks for third-person) Load the autosave from the title screen and jump into the game (bot harness).
-- RE8 1.2.3.9 (found 2026-11-26): app.SaveLoadHelper.StartLoadAuto(Object) reads the autosave,
-- app.SceneTransitionManager.requestLoadGameJump(Boolean) enters it. Runs as a per-frame job in `bot`.
local H = sdk.find_type_definition("app.SaveLoadHelper")
local function st(name, ...) local m = H:get_method(name) return m and m:call(nil, ...) end
local has_auto = st("HasAutoSave")
local out = { "HasAutoSave=" .. tostring(has_auto), "HasSaveSlot(0)=" .. tostring(st("HasSaveSlot(System.Int32, System.Boolean)", 0, false)) }
if not has_auto then return table.concat(out, " ") .. " -> no autosave, not loading" end
local ok, h = pcall(st, "StartLoadAuto(System.Object)", nil)
out[#out + 1] = "StartLoadAuto ok=" .. tostring(ok) .. " handle=" .. tostring(h)
bot.load = { t0 = os.clock(), phase = "loading", log = out }
re.on_frame(function()
    local L = bot.load
    if not L or L.phase == "done" then return end
    local now = os.clock()
    if L.phase == "loading" then
        local busy = st("IsNowLoad")
        if not busy and now - L.t0 > 0.5 then
            local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
            local ok2, err = pcall(stm.call, stm, "requestLoadGameJump", bot.load_tps == true)
            L.log[#L.log + 1] = string.format("load finished after %.1f s; requestLoadGameJump ok=%s %s", now - L.t0, tostring(ok2), ok2 and "" or tostring(err))
            L.phase, L.t1 = "jumping", now
        elseif now - L.t0 > 30 then
            L.log[#L.log + 1] = "load still busy after 30 s" L.phase = "done"
        end
    elseif L.phase == "jumping" then
        local p = sdk.get_managed_singleton("app.PropsManager")
        local go = p and p:get_field("<Player>k__BackingField")
        local name = go and go:call("get_Name")
        if name == "pl1000" then
            L.log[#L.log + 1] = string.format("in the game after %.1f s (player pl1000)", now - L.t1) L.phase = "done"
        elseif now - L.t1 > 120 then
            L.log[#L.log + 1] = "no pl1000 after 120 s (player=" .. tostring(name) .. ")" L.phase = "done"
        end
    end
    fs.write("coop8_load.txt", table.concat(L.log, "\n") .. "\nphase=" .. L.phase)
end)
return table.concat(out, " ")

