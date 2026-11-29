-- dev only: the enemy scan's cost, in parts
local out = {}
local function bench(name, n, f)
    local t0 = os.clock()
    local r
    for _ = 1, n do r = f() end
    out[#out + 1] = string.format("%s %.4f ms (%s)", name, (os.clock() - t0) * 1000 / n, tostring(r))
end
local function scene() return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") end
local sc = scene()
bench("get scene", 500, scene)
local t = sdk.typeof("app.Spawn.EnemySpawnInfo")
bench("findComponents", 200, function() return sc:call("findComponents(System.Type)", t) end)
local arr = sc:call("findComponents(System.Type)", t)
bench("get_elements", 200, function() return #arr:get_elements() end)
local list = arr:get_elements()
bench("loop addr+inst", 100, function() local n = 0 for _, i in ipairs(list) do i:get_address() if i:call("get_spawnInstance") then n = n + 1 end end return n end)
bench("loop isSpawned+isCompleted", 100, function() local n = 0 for _, i in ipairs(list) do if i:call("get_isSpawned") then n = n + 1 end i:call("get_isCompleted") end return n end)
return table.concat(out, "\n")
