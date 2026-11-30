-- t_look_list.lua (dev test): the characters a player can appear as (COOP8_LOOKS, coop8_ghost.lua) are well formed:
-- Ethan first (the body's own meshes, no parts), every key unique and plain, every other entry a folder and its parts
-- as lowercase file paths (the game knows a loaded file by the exact text asked for; the list's spelling is lowercase),
-- groups from the menu's five; coop8_look_by_key finds a key and gives Ethan for one it doesn't know (a newer
-- version's character).
if type(COOP8_LOOKS) ~= "table" or not coop8_look_by_key then return "FAIL: no COOP8_LOOKS / coop8_look_by_key" end
local GROUPS = { Heroes = true, Villains = true, Villagers = true, Soldiers = true, Monsters = true }
local bad, seen, parts = {}, {}, 0
for i, c in ipairs(COOP8_LOOKS) do
    local k = tostring(c.key)
    if type(c.key) ~= "string" or not c.key:match("^[a-z0-9_]+$") then bad[#bad + 1] = i .. ": key" end
    if seen[k] then bad[#bad + 1] = k .. ": twice" end
    seen[k] = true
    if type(c.name) ~= "string" or c.name == "" then bad[#bad + 1] = k .. ": name" end
    if not GROUPS[c.group] then bad[#bad + 1] = k .. ": group " .. tostring(c.group) end
    if i == 1 then
        if k ~= "ethan" or c.parts ~= nil then bad[#bad + 1] = "first isn't Ethan without parts" end
    elseif type(c.dir) ~= "string" or type(c.parts) ~= "table" or #c.parts == 0 then
        bad[#bad + 1] = k .. ": no folder / parts"
    else
        for _, p in ipairs(c.parts) do
            parts = parts + 1
            if not (c.dir .. p):match("^[a-z0-9_/]+$") then bad[#bad + 1] = k .. ": path " .. c.dir .. p end
        end
    end
end
local unk = coop8_look_by_key("no_such_one")
if not unk or unk.key ~= "ethan" then bad[#bad + 1] = "an unknown key isn't Ethan" end
if not coop8_look_by_key(nil) or coop8_look_by_key(nil).key ~= "ethan" then bad[#bad + 1] = "nil isn't Ethan" end
local h = coop8_look_by_key("heisenberg")
if not h or h.name ~= "Heisenberg" then bad[#bad + 1] = "heisenberg not found" end
return (#bad == 0 and "PASS" or "FAIL") .. string.format(" %d characters, %d parts; problems: %s", #COOP8_LOOKS, parts,
    #bad > 0 and table.concat(bad, "; ") or "none")
