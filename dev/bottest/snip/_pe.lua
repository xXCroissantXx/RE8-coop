EVENT_NAME = "c10e050_00"
-- Ask the game to play a story event by name (EVENT_NAME set by the runner) through GameEventManager, then
-- watch isRunningEvent(name) each frame; progress in coop8_event_run.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local gem = B.find_all("app.GameEventManager")[1]
if not gem then return "no GameEventManager" end
local name = EVENT_NAME
local ok, err = pcall(gem.call, gem, "requestPlayEventImpl", name, nil, false, nil)
local W = { name = name, t0 = os.clock(), started = nil, log = { "request ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))) } }
bot.ev = W
re.on_frame(function()
    if bot.ev ~= W or W.done then return end
    local now = os.clock() - W.t0
    local run = safe(gem.call, gem, "isRunningEvent(System.String, System.Boolean)", name, false)
    if run and not W.started then W.started = now W.log[#W.log + 1] = string.format("running after %.1f s", now) end
    if W.started and not run then W.done = true W.log[#W.log + 1] = string.format("ended after %.1f s (ran %.1f s)", now, now - W.started) end
    if not W.started and now > 20 then W.done = true W.log[#W.log + 1] = "never started in 20 s" end
    if now > 300 then W.done = true W.log[#W.log + 1] = "still running after 300 s" end
    if W.done or math.floor(now) ~= W.last then W.last = math.floor(now) pcall(fs.write, "coop8_event_run.txt", table.concat(W.log, "\n") .. "\nstate=" .. (W.done and "done" or "watching") .. " " .. B.state()) end
end)
return W.log[1]
