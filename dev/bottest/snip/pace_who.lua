-- pace_who.lua (dev only): whose movement settings our player has, and every number in them.
local o = {}
local function nums(tag, x) if not x then o[#o + 1] = tag .. " nil" return end
    for _, f in ipairs(x:get_type_definition():get_fields()) do if not f:is_static() then local ok, v = pcall(x.get_field, x, f:get_name()) if ok and type(v) == "number" then o[#o + 1] = tag .. "." .. f:get_name() .. "=" .. string.format("%.4g", v) end end end end
local go = B.player()
o[1] = go:call("get_Name")
for _, c in ipairs(coop8_elements(go:call("get_Components"))) do
    local n = c:get_type_definition():get_full_name()
    if n:find("^app%.PlayerUpdater") then o[#o + 1] = n local m = c:call("get_playerMovement") nums("movement", m) local ok, p = pcall(m.call, m, "get_playerMovementParam") nums("param", ok and p or nil) end
    if n:find("^app%.PlayerConfigure") then o[#o + 1] = n local cfg = c:get_field("configuration") local mc = cfg and cfg:get_field("movementConfiguration")
        nums("config", mc and mc:get_field("playerMovementConfig")) nums("water", mc and mc:get_field("playerMovementWaterConfig")) end
end
return table.concat(o, string.char(10))
