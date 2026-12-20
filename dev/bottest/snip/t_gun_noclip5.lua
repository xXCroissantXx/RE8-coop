-- t_gun_noclip5.lua (dev test, playtest 2026-12-19: "my friend bought the dragoon machine gun and I don't see it on my
-- screen ... I don't see the usm ai on my screen either"). A gun this game doesn't own is built from the friend's paths
-- ("wres") and posed with clip 5 (Ethan's guns' "idle in hand"): the USM-AI's bank (ri3117.motbank) has only clips 2, 4,
-- 10, 20 and the Dragoon's (ri3113.motbank) only 10 and 20 (bot B, one clip id a frame), so they were never posed and
-- never shown. Fed the friend's own events for each, the gun must be posed within 3 s.
--   running ...  ->  TGN.result
local function ev(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
local GUNS = {
    { "ri3124_Inventory", "Character/It/it02/005/it02_005_Handgun_Chris", "Character/It/Animation/it02_005/motbank/ri3117.motbank", "Character/It/Animation/it02_005/ri3117.jmap" },
    { "ri3125_Inventory", "Character/It/it02/065/it02_065_Machinegun_HoundWolf01", "Character/It/Animation/it02_065/motbank/ri3113.motbank", "Character/It/Animation/it02_065/it02_065.jmap" },
    { "ri3115_Inventory", "Character/It/it02/010/it02_010_Gyrojet_Pistol", "Character/It/Animation/it02_010/motbank/it02_010.motbank", "Character/It/Animation/it02_010/it02_010.jmap" },
}
TGN = { result = nil, i = 1, t = os.clock(), got = {} }
local g = {}
TGN.g = g
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
-- built fresh (a kept model keeps the clip it last played), and posed only if its clip really plays (memory
-- village-coop-anim-plays: the layer's clip id is the one asked for, EndFrame > 0)
local function fresh(name)
    local F = coop8_weapons.F
    for k, e in pairs(F.cache or {}) do
        if k:sub(1, #name) == name then
            if e.go then pcall(e.go.call, e.go, "set_DrawSelf", false) end
            F.cache[k] = nil
        end
    end
    F.sig = nil
end
local function plays(F)
    local layer = F.motion and safe(F.motion.call, F.motion, "getLayer", 0)
    if not layer then return false end
    local e = tonumber(safe(layer.call, layer, "get_EndFrame") or 0) or 0
    return e > 0 and safe(layer.call, layer, "get_MotionID") == F.clip
end
local function feed(gun)
    fresh(gun[1])
    ev("wres " .. gun[1] .. " " .. gun[3] .. " " .. gun[4] .. " - -")
    ev("wequip " .. gun[1] .. " " .. gun[2] .. " R_Wep -0.0736 -0.0295 0.0208 0.50906 -0.49200 -0.39528 0.58528")
end
feed(GUNS[1])
re.on_frame(function()
    if TGN.g ~= g or TGN.result then return end
    local gun = GUNS[TGN.i]
    local F = coop8_weapons.F
    if not (F.info and F.info.name == gun[1]) then                      -- (the other bot's own gun events come in too)
        local ev2 = function(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
        ev2("wequip " .. gun[1] .. " " .. gun[2] .. " R_Wep -0.0736 -0.0295 0.0208 0.50906 -0.49200 -0.39528 0.58528")
    end
    local now = os.clock()
    if F.info and F.info.name == gun[1] and F.posed and plays(F) then
        local ok = ({ ri3124_Inventory = { [2] = 1, [4] = 1, [10] = 1, [20] = 1 }, ri3125_Inventory = { [10] = 1, [20] = 1 },
            ri3115_Inventory = { [5] = 1 } })[gun[1]][F.clip]
        TGN.got[#TGN.got + 1] = gun[1]:sub(1, 6) .. " posed (clip " .. tostring(F.clip) .. (ok and ")" or ": NOT one its bank has)")
        if not ok then TGN.bad = true end
    elseif now - TGN.t > 3.0 then
        TGN.got[#TGN.got + 1] = gun[1]:sub(1, 6) .. " NOT posed"
        TGN.bad = true
    else
        return
    end
    TGN.i, TGN.t = TGN.i + 1, now
    if TGN.i > #GUNS then
        TGN.result = (TGN.bad and "FAIL " or "PASS ") .. table.concat(TGN.got, ", ")
    else
        feed(GUNS[TGN.i])
    end
end)
return "running ..."
