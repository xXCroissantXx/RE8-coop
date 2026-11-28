-- coop8_flowtrace.lua: DEV / BOT-TEST ONLY (never shipped). Logs every level-flow call (what advances the story and
-- with what arguments) plus story-number changes to reframework/data/coop8_flow_log.txt.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local buf = {}
local function add(s) buf[#buf + 1] = os.date("%H:%M:%S ") .. s end
local function str(a) return tostring(safe(function() return sdk.to_managed_object(a):call("ToString") end)) end
local function owner(a) return tostring(safe(function() return sdk.to_managed_object(a):call("get_GameObject"):call("get_Name") end)) end
local function u32(a) return tostring(sdk.to_int64(a) & 0xFFFFFFFF) end
local M = sdk.find_type_definition("app.LevelFlowManager")
local C = sdk.find_type_definition("app.LevelFlowController")
local function hk(td, name, fmt)
    local m = td and td:get_method(name)
    if m then sdk.hook(m, function(args) local ok, s = pcall(fmt, args) add(name .. " " .. tostring(s)) end, function(r) return r end) end
end
hk(M, "requestChangeProgressiveNumber", function(a) return str(a[3]) .. " " .. u32(a[4]) end)
hk(M, "sendNext", function(a) return u32(a[3]) .. " " .. str(a[4]) end)
hk(M, "sendNextNode", function(a) return str(a[3]) end)
hk(M, "sendBattleEnd", function(a) return str(a[3]) end)
hk(M, "sendEventEnd", function(a) return str(a[3]) end)
hk(M, "setChapterStart", function(a) return u32(a[3]) end)
hk(M, "setCompleteChapterFlag", function(a) return u32(a[3]) end)
hk(M, "requestStartFlow", function() return "" end)
hk(M, "requestReset", function() return "" end)
hk(M, "InGameJumpReset", function() return "" end)
hk(M, "executeInitialAction", function(a) return owner(a[3]) end)
hk(C, "setProgressiveNumber", function(a) return owner(a[2]) .. " " .. u32(a[3]) end)
hk(C, "changeProgressiveNumber", function(a) return owner(a[2]) .. " " .. u32(a[3]) .. " " .. tostring(sdk.to_int64(a[4]) & 1) end)
local gem = sdk.find_type_definition("app.GameEventManager")
hk(gem, "requestPlayEventImpl", function(a) return str(a[3]) end)
local known, t0, last_flush = nil, 0, 0
re.on_frame(function()
    local now = os.clock()
    if now - t0 > 0.2 then
        t0 = now
        local m = sdk.get_managed_singleton("app.LevelFlowManager")
        local d = m and safe(m.get_field, m, "ProgressiveNumberList")
        local entries = d and (safe(d.get_field, d, "_entries") or safe(d.get_field, d, "entries"))
        local el = entries and safe(entries.get_elements, entries)
        if el then
            local cur = {}
            for _, e in ipairs(el) do
                local k, v = safe(e.get_field, e, "key"), safe(e.get_field, e, "value")
                if k ~= nil and type(v) == "number" then
                    if type(k) == "userdata" then k = safe(k.call, k, "ToString") end
                    if k then cur[k] = v if known and known[k] ~= v then add("NUMBER " .. k .. " " .. tostring(known[k]) .. " -> " .. v) end end
                end
            end
            known = cur
        end
    end
    if #buf > 0 and now - last_flush > 1 then
        last_flush = now
        local old = fs.read("coop8_flow_log.txt") or ""
        if #old > 400000 then old = old:sub(-200000) end
        fs.write("coop8_flow_log.txt", old .. table.concat(buf, "\n") .. "\n")
        buf = {}
    end
end)
