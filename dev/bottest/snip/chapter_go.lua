-- Ask the game to change chapter in game (CHAPTER set by the runner) and watch the transition; coop8_chapter.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local ok, err = pcall(stm.call, stm, "requestChangeChapter_InGame", CHAPTER)
local W = { t0 = os.clock(), log = { "requestChangeChapter_InGame(" .. CHAPTER .. ") ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))) } }
bot.ch = W
re.on_frame(function()
    if bot.ch ~= W or W.done then return end
    local t = os.clock() - W.t0
    local cur = tostring(safe(stm.call, stm, "get_CurrentChapter"))
    local run = safe(stm.call, stm, "get_isRunningTransition")
    local key = cur .. "|" .. tostring(run) .. "|" .. tostring(safe(stm.get_field, stm, "MainLoopNo"))
    if key ~= W.key then W.key = key W.log[#W.log + 1] = string.format("%.1f s: chapter=%s transition=%s loop=%s", t, cur, tostring(run), tostring(safe(stm.get_field, stm, "MainLoopNo"))) end
    if (t > 5 and not run and cur == CHAPTER) or t > 240 then W.done = true W.log[#W.log + 1] = "end: " .. B.state() end
    if W.done or math.floor(t) ~= W.sec then W.sec = math.floor(t) pcall(fs.write, "coop8_chapter.txt", table.concat(W.log, "\n") .. "\nstate=" .. (W.done and "done" or "watching")) end
end)
return W.log[1]
