-- _water.lua (dev only): our player's water object: the pace it holds for being fully under water (WTR_SET puts a value in)
local up for _, c in ipairs(B.player():call("get_Components"):get_elements()) do if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then up = c end end
local m = up:call("get_playerMovement") local w = m:get_field("PlayerMovementWater")
if not w then return "no water object on " .. m:get_type_definition():get_full_name() end
WTR = WTR or {}
if WTR_SET then w:set_field("<completeUnderWaterSpeedRate>k__BackingField", WTR_SET + 0.0) WTR_SET = nil end
WTR.w = w
return string.format("%s rate %.3f depth %.2f in %s under %s", w:get_type_definition():get_full_name(), w:get_field("<completeUnderWaterSpeedRate>k__BackingField"),
    w:get_field("<completeUnderWaterDepth>k__BackingField"), tostring(w:get_field("<isInWaterArea>k__BackingField")), tostring(w:get_field("<isInCompleteUnderWaterArea>k__BackingField")))
