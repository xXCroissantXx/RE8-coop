-- ch_world.lua (dev): this game's world, a line per saved record: "<type> <guid> <hash> <values>" (t_hostworld_chapters.py
-- compares two of them). Written to coop8_chworld.txt.
local secs, list = coop8_hostworld_snapshot()
local out = {}
for _, s in ipairs(secs) do
    local l = coop8_hostworld_write({ s })
    local g = "?"
    for k = #l, 1, -1 do if #l[k] == 32 and not l[k]:find("%X") then g = l[k] break end end
    out[#out + 1] = (l[2] or "?"):sub(2):gsub("app%.", "") .. " " .. g .. " " .. coop8_check_hash(table.concat(l, "\n")) .. " " .. table.concat(l, "|"):sub(1, 3000)
end
pcall(list.call, list, "Clear")
fs.write("coop8_chworld.txt", table.concat(out, "\n"))
return tostring(#out)
