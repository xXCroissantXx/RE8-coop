-- ChapterFolderController: read its state; if CFC_GO = {from, to} is set, request the in-game chapter change and
-- log Rno / running / chapter / player as they change (coop8_chapter.txt).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local c = B.find_all("app.ChapterFolderController")[1]
if not c then return "no ChapterFolderController" end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local function st()
    local p = B.player()
    local pos = p and p:call("get_Transform"):call("get_Position")
    return string.format("rno=%s running=%s cur=%s target=%s stmChapter=%s transition=%s player=%s", tostring(safe(c.call, c, "get_Rno")),
        tostring(safe(c.call, c, "get_isRunningInGameChapterJump")), tostring(safe(c.call, c, "get_ChangeCurrent")), tostring(safe(c.call, c, "get_ChangeTarget")),
        tostring(safe(stm.call, stm, "get_CurrentChapter")), tostring(safe(stm.call, stm, "get_isRunningTransition")),
        pos and string.format("%s %.1f %.1f %.1f", p:call("get_Name"), pos.x, pos.y, pos.z) or "none")
end
local out = { "on " .. tostring(c:call("get_GameObject"):call("get_Name")), st() }
for _, ch in ipairs({ "Chapter1", "Chapter2", "Chapter2_1", "Chapter3_1" }) do
    out[#out + 1] = ch .. ": exists=" .. tostring(safe(c.call, c, "existChapterFolder", ch)) .. " active=" .. tostring(safe(c.call, c, "checkActive", ch)) .. " startRoom=" .. tostring(safe(c.call, c, "getStartRoom", ch))
end
if CFC_GO then
    out[#out + 1] = "request ok=" .. tostring(pcall(c.call, c, "requestChangeChapter_InGame", CFC_GO[1], CFC_GO[2]))
    local W = { t0 = os.clock(), log = {} }
    bot.ch = W
    re.on_frame(function()
        if bot.ch ~= W or W.done then return end
        local t = os.clock() - W.t0
        local key = st():gsub("%-?%d+%.%d", "#")      -- position changes don't make new lines
        if key ~= W.key then W.key = key W.log[#W.log + 1] = string.format("%.1f s: %s", t, st()) end
        if t > 180 or (t > 15 and B.player() and not safe(c.call, c, "get_isRunningInGameChapterJump") and not safe(stm.call, stm, "get_isRunningTransition")) then
            W.done = true W.log[#W.log + 1] = "end: " .. B.state() end
        if W.done or math.floor(t) ~= W.sec then W.sec = math.floor(t) pcall(fs.write, "coop8_chapter.txt", table.concat(W.log, "\n") .. "\nstate=" .. (W.done and "done" or "watching")) end
    end)
end
return table.concat(out, "\n")
