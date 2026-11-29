-- t_gun_cache.lua (dev test): the friend switching weapons fast (the owner did, playtest 2026-11-29: knife <->
-- handgun every few s) doesn't build and destroy a model each time; each weapon's model is made once and reused
-- (the friend's game crashed 14 ms after one of those rebuilds). Counts distinct model objects over 20 switches.
local W = coop8_weapons
local msgs = {
    "wequip ri3046_Inventory Character/It/it02/000/it02_000_Handgun_01 R_Wep -0.0814 -0.0371 0.0164 -0.59472 0.46465 0.36686 -0.54390",
    "wequip ri3022_Inventory Character/It/it01/000/it01_000_Blade_Knife R_Wep -0.0776 -0.0294 0.0000 0.31007 -0.31419 -0.56796 0.69466",
    "wequip -",
}
local ME = { t0 = os.clock(), i = 0, seen = {}, n = 0 }
TGC = ME
re.on_frame(function()
    if TGC ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if ME.i < 20 and t > ME.i * 0.2 then
        ME.i = ME.i + 1
        for _, h in ipairs(coop8_event_handlers) do pcall(h, msgs[(ME.i - 1) % #msgs + 1]) end
    end
    local go = W.F and W.F.go
    local a = go and go:get_address()
    if a and not ME.seen[a] then ME.seen[a] = true ME.n = ME.n + 1 end
    if t > 5 then
        for _, h in ipairs(coop8_event_handlers) do pcall(h, "wequip -") end
        ME.result = (ME.n <= 2 and "PASS" or "FAIL") .. string.format(" %d distinct weapon models over 20 switches (want at most 2: one per weapon)", ME.n)
    end
end)
return "switching 20 times"
