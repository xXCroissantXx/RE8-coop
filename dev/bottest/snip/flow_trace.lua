-- Dev: log every level-flow call (who advances the story, with what) to FT.log; FT.take() returns and clears.
_G.FT = _G.FT or { log = {} }
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
if not FT.hooked then
    FT.hooked = true
    local function str(a) return tostring(safe(function() return sdk.to_managed_object(a):call("ToString") end)) end
    local function owner(a) return tostring(safe(function() return sdk.to_managed_object(a):call("get_GameObject"):call("get_Name") end)) end
    local M = sdk.find_type_definition("app.LevelFlowManager")
    local C = sdk.find_type_definition("app.LevelFlowController")
    local function hk(td, name, fmt)
        local m = td:get_method(name)
        if m then sdk.hook(m, function(args) FT.log[#FT.log + 1] = string.format("%.2f %s %s", os.clock(), name, fmt(args)) end, function(r) return r end) end
    end
    hk(M, "requestChangeProgressiveNumber", function(a) return str(a[3]) .. " " .. tostring(sdk.to_int64(a[4]) & 0xFFFFFFFF) end)
    hk(M, "sendNext", function(a) return tostring(sdk.to_int64(a[3]) & 0xFFFFFFFF) .. " " .. str(a[4]) end)
    hk(M, "sendNextNode", function(a) return str(a[3]) end)
    hk(M, "sendBattleEnd", function(a) return str(a[3]) end)
    hk(M, "sendEventEnd", function(a) return str(a[3]) end)
    hk(M, "setChapterStart", function(a) return tostring(sdk.to_int64(a[3]) & 0xFFFFFFFF) end)
    hk(M, "setCompleteChapterFlag", function(a) return tostring(sdk.to_int64(a[3]) & 0xFFFFFFFF) end)
    hk(M, "requestStartFlow", function(a) return "" end)
    hk(M, "requestReset", function(a) return "" end)
    hk(M, "InGameJumpReset", function(a) return "" end)
    for _, n in ipairs({ "setProgressiveNumber", "setProgressiveNode", "setProgressiveNumber_External" }) do
        hk(C, n, function(a) return owner(a[2]) .. " " .. tostring(sdk.to_int64(a[3]) & 0xFFFFFFFF) end)
    end
    hk(C, "changeProgressiveNumber", function(a) return owner(a[2]) .. " " .. tostring(sdk.to_int64(a[3]) & 0xFFFFFFFF) .. " " .. tostring(sdk.to_int64(a[4]) & 1) end)
end
function FT.take() local t = table.concat(FT.log, "\n") FT.log = {} return t end
function FT.nodes()
    local out = {}
    local nums = coop8_story_numbers() or {}
    for _, c in ipairs(B.find_all("app.LevelFlowController")) do
        local bt, go = c:get_field("FSM"), c:call("get_GameObject")
        local n = go:call("get_Name")
        out[#out + 1] = n .. " node=" .. tostring(bt:call("getCurrentNodeName", 0)) .. " number=" .. tostring(nums[n])
    end
    return table.concat(out, "; ")
end
return "flow trace ready"
