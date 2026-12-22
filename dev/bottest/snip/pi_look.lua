-- pi_look.lua (dev): where the game would put this player at a load: the restart point and the saved position
local o = {}
for _, tn in ipairs({ "app.PlayerInfoHolder", "app.Ch10PlayerInfoHolder" }) do
    local h = sdk.get_managed_singleton(tn)
    if h then
        local function v(f) local x = h:get_field(f) return x and string.format("%.1f,%.1f,%.1f", x.x, x.y, x.z) or "-" end
        local px = h:get_field(tn:find("Ch10") and "Ch10PlayerInfoProxy" or "PlayerInfoProxy")
        local p = px and px:call("get_savePosition")
        o[#o + 1] = tn .. (tn:find("Ch10") and "" or (" restart " .. tostring(h:get_field("IsRestartPointSet")) .. " " .. v("RestartPointPosition"))) .. " saved " .. (p and string.format("%.1f,%.1f,%.1f", p.x, p.y, p.z) or "-")
    end
end
return table.concat(o, " ; ")
