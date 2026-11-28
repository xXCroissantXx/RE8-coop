-- Recorder (bots, dev only): logs every GameEventManager.requestPlayEventImpl (event name) and every
-- DoorStateSetManager.requestDoorStateSet / ObjectiveManager.registerObjective call to coop8_events_log.txt.
-- Hooks only observe (they return the original result untouched).
if not _G.EVREC then
    local R = { lines = {}, n = 0 }
    _G.EVREC = R
    local function add(s)
        R.n = R.n + 1
        R.lines[#R.lines + 1] = string.format("%.2f %s", os.clock(), s)
        if #R.lines > 400 then table.remove(R.lines, 1) end
        pcall(fs.write, "coop8_events_log.txt", table.concat(R.lines, "\n") .. "\n")
    end
    R.add = add
    local function str(arg) local ok, s = pcall(function() return sdk.to_managed_object(arg):call("ToString") end) return ok and tostring(s) or "?" end
    local gem = sdk.find_type_definition("app.GameEventManager")
    sdk.hook(gem:get_method("requestPlayEventImpl"), function(args) add("event " .. str(args[3])) end, function(r) return r end)
    local dm = sdk.find_type_definition("app.DoorStateSetManager"):get_method("requestDoorStateSet")
    if dm then sdk.hook(dm, function(args) add("doorstate") end, function(r) return r end) end
    local om = sdk.find_type_definition("app.ObjectiveManager")
    sdk.hook(om:get_method("registerObjective"), function(args) add("objective register") end, function(r) return r end)
    sdk.hook(om:get_method("drawUpdateObjectiveGUI"), function(args) add("objective shown") end, function(r) return r end)
end
return "recorder on, " .. _G.EVREC.n .. " lines so far"
