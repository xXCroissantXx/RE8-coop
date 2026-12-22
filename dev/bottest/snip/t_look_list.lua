-- t_look_list.lua (dev test): the characters (COOP8_LOOKS, coop8_ghost.lua; cut to Ethan, Chris, Rose and Heisenberg
-- 2026-11-30). Ethan first; Chris's three outfits on the "Chris" page; every character but Ethan with a dir, parts, a
-- number lift and its physics files well formed, and no guns of its own (each player's real guns are drawn, owner
-- 2026-11-30); Lady Dimitrescu for The Mercenaries (2026-12-22; on Ethan's clips her long legs need a high lift); a key this version doesn't know (v0.4.4's "chris", a newer version's) is Ethan.
if not (COOP8_LOOKS and coop8_look_by_key) then return "FAIL: no character list" end
local bad = {}
local want = { "ethan", "chris_coat", "chris_gear", "chris_nv", "rose", "heisenberg", "dimitrescu" }
for i, k in ipairs(want) do
    if not COOP8_LOOKS[i] or COOP8_LOOKS[i].key ~= k then bad[#bad + 1] = "entry " .. i .. " is " .. tostring(COOP8_LOOKS[i] and COOP8_LOOKS[i].key) .. ", want " .. k end
end
if #COOP8_LOOKS ~= #want then bad[#bad + 1] = #COOP8_LOOKS .. " characters, want " .. #want end
local parts = 0
for i, c in ipairs(COOP8_LOOKS) do
    if i > 1 then
        if type(c.dir) ~= "string" or type(c.parts) ~= "table" or #c.parts == 0 then bad[#bad + 1] = c.key .. ": no dir / parts" end
        if type(c.lift) ~= "number" or math.abs(c.lift) > (c.key == "dimitrescu" and 0.6 or 0.15) then bad[#bad + 1] = c.key .. ": lift " .. tostring(c.lift) end
        if c.chain ~= nil and type(c.chain) ~= "string" then bad[#bad + 1] = c.key .. ": chain" end
        for pi, p in pairs(c.part_chain or {}) do if not c.parts[pi] or type(p) ~= "string" then bad[#bad + 1] = c.key .. ": part_chain " .. tostring(pi) end end
        if c.facial and (not c.parts[c.facial[1]] or type(c.facial[2]) ~= "string") then bad[#bad + 1] = c.key .. ": facial" end
        if c.flare and (type(c.flare[1]) ~= "number" or type(c.flare[2]) ~= "number") then bad[#bad + 1] = c.key .. ": flare" end
        if c.guns ~= nil then bad[#bad + 1] = c.key .. ": guns of its own" end
        if c.hair ~= nil then
            local h = c.hair
            local ok = type(h) == "table" and c.parts[h[1]] ~= nil and type(h[2]) == "table" and #h[2] == 3
            for _, v in ipairs(ok and h[2] or {}) do if type(v) ~= "number" or v < 0 or v > 1 then ok = false end end
            if not ok then bad[#bad + 1] = c.key .. ": hair" end
        end
        if (c.group ~= nil) ~= (c.short ~= nil) then bad[#bad + 1] = c.key .. ": group without short name" end
        parts = parts + #c.parts
    end
end
-- (the two whose hair materials have no colour of their own, owner 2026-11-30: Rose's hair drew pale)
for _, k in ipairs({ "rose", "heisenberg" }) do
    if not coop8_look_by_key(k).hair then bad[#bad + 1] = k .. ": no hair colour" end
end
for _, k in ipairs({ "chris_coat", "chris_gear", "chris_nv" }) do
    if coop8_look_by_key(k).group ~= "Chris" then bad[#bad + 1] = k .. " not on Chris's page" end
end
if coop8_look_by_key("chris").key ~= "ethan" then bad[#bad + 1] = "v0.4.4's chris isn't Ethan here" end
if coop8_look_by_key("no_such_one").key ~= "ethan" then bad[#bad + 1] = "an unknown key isn't Ethan" end
return (#bad == 0 and "PASS" or "FAIL") .. string.format(" %d characters, %d parts; problems: %s", #COOP8_LOOKS, parts,
    #bad == 0 and "none" or table.concat(bad, "; "))
