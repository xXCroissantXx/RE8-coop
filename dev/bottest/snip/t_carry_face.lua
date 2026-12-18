-- t_carry_face.lua (dev test, audit 2026-12-18, A6): the carried baby's face clip (a part sent as "mesh@bank@clip")
-- counted as a new carried thing: sent at once and the whole model destroyed and built again on every change (blinks).
-- Clips are left out of what counts as a change, on both sides (as the body's clip already was).
local mk, ck = coop8_carry_mask_parts, coop8_carry_key
if not (mk and ck) then return "FAIL coop8_carry_mask_parts / coop8_carry_key missing" end
local bad = {}
local function same(what, a, b) if a ~= b then bad[#bad + 1] = what .. ": " .. tostring(a) .. " vs " .. tostring(b) end end
local function differ(what, a, b) if a == b then bad[#bad + 1] = what .. ": both " .. tostring(a) end end
same("face clip", mk("Ch/face@Ch/fac.motbank@1;Ch/hair"), mk("Ch/face@Ch/fac.motbank@3;Ch/hair"))
same("face clip last", mk("Ch/hair;+Ch/eye@Ch/e.motbank@12"), mk("Ch/hair;+Ch/eye@Ch/e.motbank@2"))
differ("another part", mk("Ch/face@Ch/fac.motbank@1;Ch/hair"), mk("Ch/face@Ch/fac.motbank@1;Ch/hat"))
same("sender key", ck("Baby R_Hand Ch/body Ch/b.motbank 5 Ch/face@Ch/f.motbank@1"),
    ck("Baby R_Hand Ch/body Ch/b.motbank 7 Ch/face@Ch/f.motbank@2"))
differ("sender key, other body", ck("Baby R_Hand Ch/body Ch/b.motbank 5 -"), ck("Baby R_Hand Ch/body2 Ch/b.motbank 5 -"))
return #bad == 0 and "PASS 5 cases" or ("FAIL " .. table.concat(bad, "; "))
