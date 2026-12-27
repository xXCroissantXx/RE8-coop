-- pace_cfg.lua (dev probe): this copy's player's movement settings: the base ones, the motion blends, the root scale. PACE_SET = { field = value } sets base ones.
local go = B.player() local mc, out = nil, {}
for _, c in ipairs(go:call("get_Components"):get_elements()) do
    if c:get_type_definition():get_full_name():find("^app%.PlayerConfigure") then mc = c:get_field("configuration"):get_field("movementConfiguration") end
end
local base = mc:get_field("playerMovementConfig")
for k, v in pairs(PACE_SET or {}) do base:set_field(k, v + 0.0) end PACE_SET = nil
local function all(o, name)
    for _, f in ipairs(o:get_type_definition():get_fields()) do
        local v = o:get_field(f:get_name()) if type(v) == "number" then out[#out + 1] = name .. f:get_name() .. "=" .. string.format("%.3f", v) end
    end
end
all(base, "") pcall(function() all(mc:get_field("PlayerMotionTransitionConfig"):get_field("PlayerMotionTransitionParam"), "blend.") end)
local m = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
out[#out + 1] = "RootPositionScale=" .. tostring(m:get_field("RootPositionScale")) .. " xyz=" .. tostring(m:get_field("IsRootPositionScaleXYZ"))
return table.concat(out, " ")
