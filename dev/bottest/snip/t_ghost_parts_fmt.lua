-- t_ghost_parts_fmt.lua (pure dev test): the "gparts" text round trip (coop8_ghost.lua): sorted keys, empty lists kept
-- (a mesh with every part on), junk ignored
local fmt, parse = coop8_ghost_parts_format, coop8_ghost_parts_parse
if not fmt or not parse then return "FAIL: coop8_ghost_parts_format / _parse missing" end
local bad = {}
local function eq(a, b, what) if a ~= b then bad[#bad + 1] = what .. ": got [" .. tostring(a) .. "] want [" .. tostring(b) .. "]" end end
local t = { ["1260"] = { 0, 2, 3 }, ["1201"] = { 3, 4, 6, 10 }, ["1220"] = {} }
eq(fmt(t), "1201:3,4,6,10 1220: 1260:0,2,3", "format")
local p = parse("1201:3,4,6,10 1220: 1260:0,2,3")
eq(p["1201"] and table.concat(p["1201"], ","), "3,4,6,10", "parse 1201")
eq(p["1220"] and #p["1220"], 0, "parse empty 1220")
eq(p["1260"] and p["1260"][1], 0, "parse 1260 first (a number)")
eq(fmt(parse(fmt(t))), fmt(t), "round trip")
local n = 0 for _ in pairs(parse("")) do n = n + 1 end
eq(n, 0, "parse empty text")
local j = parse("hello 12:x 1202:4,5,6")
eq(j["1202"] and table.concat(j["1202"], ","), "4,5,6", "parse with junk around")
return (#bad == 0 and "PASS" or "FAIL") .. " gparts text: " .. (#bad == 0 and "format, parse, round trip, empty, junk" or table.concat(bad, "; "))
