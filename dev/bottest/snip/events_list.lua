-- Read-only: every GameEventSetting in the scene (object name, folder, plain fields), the GameEventManager's
-- running events, and the ObjectiveManager's objectives (count, latest message).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local gem = B.find_all("app.GameEventManager")[1]
out[#out + 1] = "GameEventManager on " .. tostring(gem and gem:call("get_GameObject"):call("get_Name"))
local function plain_fields(o)
    local s, td = {}, o:get_type_definition()
    for _, f in ipairs(td:get_fields()) do
        if not f:is_static() then
            local v = safe(f.get_data, f, o)
            local ft = safe(function() return f:get_type():get_full_name() end) or ""
            if v ~= nil and type(v) ~= "userdata" then s[#s + 1] = f:get_name() .. "=" .. tostring(v)
            elseif v and ft == "System.String" then s[#s + 1] = f:get_name() .. "=" .. tostring(safe(v.call, v, "ToString"))
            elseif v and safe(v.call, v, "get_Count") then s[#s + 1] = f:get_name() .. "[" .. tostring(v:call("get_Count")) .. "]" end
        end
    end
    return table.concat(s, " ")
end
for _, c in ipairs(B.find_all("app.GameEventSetting")) do
    local go = c:call("get_GameObject")
    local f = safe(go.call, go, "get_Folder")
    out[#out + 1] = string.format("EVENT %s  folder=%s  %s", tostring(go:call("get_Name")), tostring(f and safe(f.call, f, "get_Path")), plain_fields(c))
end
if gem then
    local run = safe(gem.get_field, gem, "_RunningEventWorkList")
    out[#out + 1] = "running events: " .. tostring(run and safe(run.call, run, "get_Count"))
end
local om = sdk.get_managed_singleton("app.ObjectiveManager")
local latest = om and safe(om.call, om, "getLatestObjective")
out[#out + 1] = "latest objective: " .. tostring(latest and plain_fields(latest))
local en = om and safe(om.call, om, "getEnableObjectives")
out[#out + 1] = "enabled objectives: " .. tostring(en and (safe(en.call, en, "get_Count") or safe(en.get_size, en)))
return table.concat(out, "\n")
