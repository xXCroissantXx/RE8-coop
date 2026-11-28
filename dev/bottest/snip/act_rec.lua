-- act_rec.lua (dev only, read-only): records what the local player's body does, for sharing it on the friend's
-- body later. 5 times a second it reads the player's motion layers (MotionID / BankID / frame), the movement
-- ActionID and a few gun / interaction flags; each CHANGE is appended to reframework/data/coop8_actrec.txt.
-- Nothing in the game is changed. Off: ACTREC.on = false.
_G.ACTREC = _G.ACTREC or { on = true, last = {}, buf = {}, n = 0 }
local R = _G.ACTREC
R.on = true
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
local function updater(go)
    local comps = safe(go.call, go, "get_Components")
    for _, c in ipairs(comps and safe(comps.get_elements, comps) or {}) do
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or ""
        if tn:find("^app.PlayerUpdater") then return c end
    end
end
local function sample()
    local go = player()
    if not go then return nil end
    local o = {}
    local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local nl = mo and safe(mo.call, mo, "getLayerCount") or 0
    for i = 0, math.min(nl, 8) - 1 do
        local L = safe(mo.call, mo, "getLayer", i)
        if L then
            local id, bank = safe(L.call, L, "get_MotionID"), safe(L.call, L, "get_MotionBankID")
            local w = safe(L.call, L, "get_BlendRate") or safe(L.call, L, "get_Weight")
            o["L" .. i] = tostring(bank) .. ":" .. tostring(id) .. (w and string.format("@%.1f", w) or "")
        end
    end
    local u = updater(go)
    if u then
        local mv = safe(u.call, u, "get_playerMovement")
        local aid = mv and safe(mv.get_field, mv, "ActionID")
        o.action = aid and (tostring(safe(aid.get_field, aid, "V")) .. "/" .. tostring(safe(aid.get_field, aid, "H"))) or nil
        local g = safe(u.call, u, "get_playerGun")
        if g then
            local f = {}
            for _, n in ipairs({ "get_isAimIdle", "get_isAimMove", "get_isAttack", "get_isGuardAction" }) do
                if safe(g.call, g, n) == true then f[#f + 1] = n:sub(7) end
            end
            o.gun = table.concat(f, ",")
            local w = safe(g.call, g, "get_equipWeaponObject")
            local wgo = w and safe(w.call, w, "get_GameObject")
            o.weapon = wgo and tostring(safe(wgo.call, wgo, "get_Name")) or "-"
        end
    end
    return o
end
if not _G.ACTREC_HOOKED then
    _G.ACTREC_HOOKED = true
    local t, wt = 0, 0
    re.on_frame(function()
        local R = _G.ACTREC
        if not R.on then return end
        local now = os.clock()
        if now - t >= 0.2 then
            t = now
            local ok, o = pcall(sample)
            if ok and o then
                local ch = {}
                for k, v in pairs(o) do if R.last[k] ~= v then ch[#ch + 1] = k .. "=" .. tostring(v) end end
                if #ch > 0 then
                    table.sort(ch)
                    R.buf[#R.buf + 1] = os.date("%H:%M:%S ") .. table.concat(ch, " ")
                    R.n = R.n + 1
                end
                R.last = o
            end
        end
        if #R.buf > 0 and now - wt > 3 then
            wt = now
            local old = fs.read("coop8_actrec.txt") or ""
            if #old > 400000 then old = old:sub(-200000) end
            fs.write("coop8_actrec.txt", old .. table.concat(R.buf, "\n") .. "\n")
            R.buf = {}
        end
    end)
end
return "recording (" .. R.n .. " changes so far)"
