-- dev only: the first-person clip -> third-person pose mapping (coop8_weapons.lua) on this game's real clip names.
-- Switches the player's TargetBankType for the reading (as anim_catalog.lua does) and puts it back.
local W = coop8_weapons
local p = B.player()
local mo = p:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local own = mo:call("get_TargetBankType")
local out = { "own type " .. tostring(own) }
local cases = { { 100, { 2000, 2001, 2030, 2050, 2105, 2100, 2200, 2106, 2300, 2301, 2400, 2406, 2412, 3501, 6000 } },
                { 30, { 2001, 2200, 2201, 2205, 2208, 2407, 2440, 2471 } } }
for _, c in ipairs(cases) do
    pcall(mo.call, mo, "set_TargetBankType", c[1]); pcall(mo.call, mo, "setupMotionBank")
    for _, id in ipairs(c[2]) do
        local name = W.fp_clip_name(mo, c[1], id)
        out[#out + 1] = string.format("type %d clip %d %s -> %s", c[1], id, tostring(name), tostring(name and W.fp_slot(name)))
    end
end
pcall(mo.call, mo, "set_TargetBankType", own); pcall(mo.call, mo, "setupMotionBank")
return table.concat(out, "\n")
