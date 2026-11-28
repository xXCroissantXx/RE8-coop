CTL = { "c01_Main", "changeProgressiveNumber", 400, true }
-- CTL = { flow, method, n [, bool] }: call a LevelFlowController method (dev experiment).
for _, c in ipairs(B.find_all("app.LevelFlowController")) do
    if c:call("get_GameObject"):call("get_Name") == CTL[1] then
        if CTL[4] ~= nil then c:call(CTL[2], CTL[3], CTL[4]) else c:call(CTL[2], CTL[3]) end
        return "called " .. CTL[2]
    end
end
return "no such flow"
