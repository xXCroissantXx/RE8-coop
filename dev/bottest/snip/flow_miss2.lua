-- flow_miss2.lua (dev): what findComponents gives when it isn't an array for Lua, and which other ways still read it
if FM then FM.stop = true end
FN = { run = (FN and FN.run or 0) + 1, n = 0, calls = 0, log = {}, sum = {} }
local S, RUN = FN, FN.run
local TD = sdk.find_type_definition("via.SceneManager")
local function add(k) S.sum[k] = (S.sum[k] or 0) + 1 end
local function try(f) local ok, r = pcall(f) return ok and tostring(r) or "ERR " .. tostring(r):sub(1, 60) end
re.on_frame(function()
    if FN ~= S or S.run ~= RUN or S.stop then return end
    S.n = S.n + 1
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), TD, "get_CurrentScene")
    for _ = 1, 6 do
        S.calls = S.calls + 1
        local arr = scene:call("findComponents(System.Type)", sdk.typeof("app.LevelFlowController"))
        local has = arr and arr.get_elements ~= nil
        if arr and not has then
            add("miss")
            local a = arr:get_address()
            local len = try(function() return arr:call("get_Length") end)
            local item = try(function() return arr:call("Get", 0):get_type_definition():get_full_name() end)
            local gv = try(function() return arr:call("GetValue(System.Int32)", 0):get_type_definition():get_full_name() end)
            local again = try(function() local o = sdk.to_managed_object(a) return o.get_elements and #o:get_elements() end)
            local re2 = try(function() local o = scene:call("findComponents(System.Type)", sdk.typeof("app.LevelFlowController")) return o.get_elements and #o:get_elements() end)
            add("len " .. len) add("Get " .. item) add("GetValue " .. gv) add("wrapped again " .. again) add("asked again " .. re2)
            if #S.log < 4 then S.log[#S.log + 1] = tostring(arr) .. " type " .. try(function() return arr:get_type_definition():get_full_name() end)
                .. " meta " .. try(function() return getmetatable(arr).__name end) end
        elseif arr and not S.good then S.good = tostring(arr) .. " type " .. arr:get_type_definition():get_full_name() .. " meta " .. try(function() return getmetatable(arr).__name end) end
    end
end)
return "measuring"
