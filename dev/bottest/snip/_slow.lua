-- _slow.lua (dev only): Rose's power on the enemy SL_ID here (SL_DO: the game's own call for it): "<state> <rate> <type>", or why not
local e = coop8_enemies and coop8_enemies.tracked[SL_ID]
if not e then return "no enemy" end
local m = e.go:call("getComponent(System.Type)", sdk.typeof("app.Pl3000SlowMarker"))
if not m then return "no marker" end
if SL_DO then
    local h = sdk.find_type_definition("app.pl3000.ESPSlowType"):get_field("BreakHash"):get_data(nil)
    local ok, err = pcall(m.call, m, "app.IPl3000SlowMarkerNotify.notifyImmediatelySlow", h)
    if not ok then return "call failed: " .. tostring(err) end
end
return tostring(m:call("getSlowMarkerState")) .. " " .. tostring(m:call("get_SlowRate")) .. " " .. tostring(m:call("get_NormalizeSlow"))
