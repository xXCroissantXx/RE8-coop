-- _rooms_off.lua (dev only): unloads the rooms whose folder name matches ROOM_PAT, the game's own way (their records are stored)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
local function walk(f, d)
    while f do
        local n = tostring(f:call("get_Name"))
        if n:find(ROOM_PAT) and f:call("get_Active") then o[#o + 1] = n .. "=" .. tostring(pcall(f.call, f, "deactivate")) end
        if d < 9 then walk(f:call("get_Child"), d + 1) end
        f = f:call("get_Next")
    end
end
walk(sc:call("get_FirstFolder"), 0)
return table.concat(o, " ")
