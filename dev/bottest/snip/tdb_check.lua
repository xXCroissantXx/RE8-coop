-- Can Lua walk the type database? (needed to find which types own requestLoadGameJump etc.)
local tdb = sdk.get_tdb and sdk.get_tdb()
if not tdb then return "no sdk.get_tdb" end
local out = {}
for _, k in ipairs({ "get_num_types", "get_type", "find_type", "get_num_methods", "get_method" }) do
    out[#out + 1] = k .. "=" .. tostring(pcall(function() return tdb[k] end) and tdb[k] ~= nil)
end
local ok, n = pcall(function() return tdb:get_num_types() end)
out[#out + 1] = "num_types=" .. tostring(ok and n or n)
return table.concat(out, " ")
