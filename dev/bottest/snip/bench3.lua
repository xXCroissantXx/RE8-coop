-- dev only: file reading costs, fs.read against io.open
local out = {}
local function bench(name, n, f)
    local t0 = os.clock()
    local ok, r
    for _ = 1, n do ok, r = pcall(f) end
    out[#out + 1] = string.format("%s %.4f ms (%s %s)", name, (os.clock() - t0) * 1000 / n, tostring(ok), tostring(r and #tostring(r)))
end
bench("fs.read(rx)", 300, function() return fs.read("coopnet_rx.txt") end)
out[#out + 1] = "io=" .. tostring(io) .. " io.open=" .. tostring(io and io.open)
bench("io.open+read+close", 300, function() local h = io.open("coopnet_rx.txt", "rb") local s = h:read("a") h:close() return s end)
local h = io.open("coopnet_rx.txt", "rb")
out[#out + 1] = "handle=" .. tostring(h)
if h then
    bench("held seek+read", 300, function() h:seek("set", 0) return h:read("a") end)
    h:close()
end
bench("fs.write", 100, function() fs.write("coopnet_bench.txt", string.rep("x", 600)) return 1 end)
bench("io write", 100, function() local w = io.open("coopnet_bench.txt", "wb") w:write(string.rep("x", 600)) w:close() return 1 end)
return table.concat(out, "\n")
