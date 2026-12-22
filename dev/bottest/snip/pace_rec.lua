-- pace_rec.lua (dev probe for pace_keys.py): records this copy's player's place every frame for PACE_SECS s (default
-- 10): PACE.rows = "t,x,z;..." (os.clock from the start, metres). PACE.view: "fps" / "tps".
local ME = { t0 = os.clock(), rows = {}, n = 0 }
PACE = ME
local secs = PACE_SECS or 10
local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode")
local ok, v = pcall(m.call, m, nil)
ME.view = (ok and v == true) and "tps" or "fps"
re.on_frame(function()
    if PACE ~= ME or ME.done then return end
    local t = os.clock() - ME.t0
    if t > secs then ME.done = true return end
    pcall(function()
        local p = B.player():call("get_Transform"):call("get_Position")
        ME.n = ME.n + 1
        ME.rows[ME.n] = string.format("%.3f,%.3f,%.3f", t, p.x, p.z)
    end)
end)
return "recording " .. ME.view
