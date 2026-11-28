-- The chapter jump waits at ChapterJumpFlowNo 4 / MainLoopNo 10 with IsLoadData true (left over from the
-- Continue load). Clear IsLoadData and log the flow as it changes; coop8_chapter.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local W = { t0 = os.clock(), log = { "set IsLoadData=false ok=" .. tostring(pcall(stm.set_field, stm, "<IsLoadData>k__BackingField", false)) } }
bot.ch = W
re.on_frame(function()
    if bot.ch ~= W or W.done then return end
    local t = os.clock() - W.t0
    local p = B.player()
    local key = string.format("flow=%s loop=%s transition=%s load=%s player=%s", tostring(safe(stm.get_field, stm, "ChapterJumpFlowNo")),
        tostring(safe(stm.get_field, stm, "MainLoopNo")), tostring(safe(stm.call, stm, "get_isRunningTransition")),
        tostring(safe(stm.call, stm, "get_IsLoadData")), tostring(p and p:call("get_Name")))
    if key ~= W.key then W.key = key W.log[#W.log + 1] = string.format("%.1f s: %s", t, key) end
    if t > 120 or (t > 8 and p and not safe(stm.call, stm, "get_isRunningTransition")) then W.done = true W.log[#W.log + 1] = "end: " .. B.state() end
    if W.done or math.floor(t) ~= W.sec then W.sec = math.floor(t) pcall(fs.write, "coop8_chapter.txt", table.concat(W.log, "\n") .. "\nstate=" .. (W.done and "done" or "watching")) end
end)
return W.log[1]
