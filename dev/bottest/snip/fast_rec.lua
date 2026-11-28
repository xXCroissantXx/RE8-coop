-- fast_rec.lua (dev only, read-only): every frame for FASTREC.secs seconds, what the local player's body plays:
-- each motion layer's MotionID / BankID / frame / blend, the active bank count, whether a layer is "jacked"
-- (an outside motion drives it), the movement ActionID, and the parent object (ladders may parent the player).
-- Changes only, into FASTREC.lines; FASTREC.dump() returns them.
_G.FASTREC = _G.FASTREC or {}
local R = _G.FASTREC
R.lines, R.last, R.until_t = {}, {}, os.clock() + (FASTREC_SECS or 4)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
function R.dump() return table.concat(R.lines, "\n") end
if not _G.FASTREC_HOOKED then
    _G.FASTREC_HOOKED = true
    re.on_frame(function()
        local R = _G.FASTREC
        if os.clock() > (R.until_t or 0) then return end
        pcall(function()
            local pm = sdk.get_managed_singleton("app.PropsManager")
            local go = pm and pm:get_field("<Player>k__BackingField")
            local m = go and go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
            if not m then return end
            local o = {}
            for i = 0, math.min(m:call("getLayerCount"), 8) - 1 do
                local L = m:call("getLayer", i)
                if L then
                    local id = L:call("get_MotionID")
                    local bk = L:call("get_MotionBankID")
                    local jk = safe(L.call, L, "get_Jacked")
                    local br = safe(L.call, L, "get_BlendRate") or 0
                    if id and id < 4294967295 then
                        o["L" .. i] = string.format("%d:%d%s@%.1f", bk or -1, id, jk and "J" or "", br)
                    else o["L" .. i] = "-" end
                end
            end
            o.banks = tostring(m:call("getActiveMotionBankCount"))
            local p = go:call("get_Transform"):call("get_Parent")
            o.parent = p and tostring(p:call("get_GameObject"):call("get_Name")) or "-"
            local ch = {}
            for k, v in pairs(o) do if R.last[k] ~= v then ch[#ch + 1] = k .. "=" .. v end end
            if #ch > 0 then table.sort(ch) R.lines[#R.lines + 1] = string.format("%.2f ", os.clock()) .. table.concat(ch, " ") end
            R.last = o
        end)
    end)
end
return "fast recording for " .. (FASTREC_SECS or 4) .. " s"
