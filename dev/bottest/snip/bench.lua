-- dev only: what common per-frame calls cost (ms per call), in the game's Lua
local out = {}
local function bench(name, n, f)
    local t0 = os.clock()
    for _ = 1, n do f() end
    out[#out + 1] = string.format("%s %.4f", name, (os.clock() - t0) * 1000 / n)
end
local rx = fs.read("coopnet_rx.txt") or ""
out[#out + 1] = "rx_bytes " .. #rx .. " rx_lines " .. select(2, rx:gsub("\n", ""))
local st = fs.read("coopnet_status.txt") or ""
out[#out + 1] = "status_bytes " .. #st
bench("fs.read(rx)", 300, function() return fs.read("coopnet_rx.txt") end)
bench("fs.read(status)", 300, function() return fs.read("coopnet_status.txt") end)
bench("fs.write(tx)", 100, function() fs.write("coopnet_bench.txt", rx:sub(1, 600)) end)
bench("singleton(PropsManager)", 2000, function() return sdk.get_managed_singleton("app.PropsManager") end)
local pm = sdk.get_managed_singleton("app.PropsManager")
bench("get_field(Player)", 2000, function() return pm:get_field("<Player>k__BackingField") end)
local p = pm:get_field("<Player>k__BackingField")
bench("getComponent(Motion)", 2000, function() return p:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion")) end)
bench("get_Transform+Position", 2000, function() return p:call("get_Transform"):call("get_Position") end)
bench("parse rx lines", 300, function() local n = 0 for l in rx:gmatch("[^\n]+") do n = n + 1 end return n end)
return table.concat(out, "\n")
