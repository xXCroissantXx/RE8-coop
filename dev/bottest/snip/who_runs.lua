-- who_runs.lua (dev only, read-only): our player's position and, for every tracked lycan, where it is, whether this
-- game runs it or follows the friend's (puppet), and its health.
local out = {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local E = coop8_enemies
local pl = safe(function() return sdk.get_managed_singleton("app.ObjectManager"):get_field("PlayerObj") end)
local function pos(go)
    local t = go and safe(go.call, go, "get_Transform")
    local v = t and safe(t.call, t, "get_Position")
    return v and string.format("%.1f %.1f %.1f", v.x, v.y, v.z) or "?"
end
out[#out + 1] = "player " .. pos(pl)
for id, e in pairs(E.tracked or {}) do
    if id:find("em1240") then
        out[#out + 1] = string.format("%s %s %s hp=%s dead=%s", E.puppets[id] and "PUPPET" or "runs  ", pos(e.go), id:match("[^/]+$"),
            tostring(safe(e.dc.call, e.dc, "get_health")), tostring(e.dead))
    end
end
table.sort(out)
return table.concat(out, "\n")
