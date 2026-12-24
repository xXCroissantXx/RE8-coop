-- _dmg_probe.lua (dev only): every hit that lands: DMG_LOG = who was hit, manual or not, the attacker, how much
DMG_LOG = {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not DMG_HOOKED then
    DMG_HOOKED = true
    sdk.hook(sdk.find_type_definition("app.DamageController"):get_method("createDamageRecord"), function(a) if DMG_ON then pcall(DMG_ON, a) end end, function(r) return r end)
end
DMG_ON = function(a)
    if #DMG_LOG > 60 then return end
    local dc, rec = sdk.to_managed_object(a[2]), sdk.to_managed_object(a[3])
    local info = rec
    local man = dc:get_field("ManualDamageInfo") or dc:get_field("<ManualDamageInfo>k__BackingField")
    local who for id, e in pairs(coop8_enemies.tracked) do if e.dc == dc or e.dc:get_address() == dc:get_address() then who = id end end
    local ow = info and safe(info.call, info, "get_AttackOwner")
    DMG_LOG[#DMG_LOG + 1] = string.format("%.2f %s manual=%s owner=%s calc=%s added=%s", os.clock(), tostring(who or "?"), tostring(man ~= nil and info ~= nil and man:get_address() == info:get_address()),
        ow and tostring(safe(ow.call, ow, "get_Name")) or "nil", tostring(rec:get_field("Damage")), "-")
end
return "probe on"
