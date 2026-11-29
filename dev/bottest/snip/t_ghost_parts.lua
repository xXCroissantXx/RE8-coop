-- t_ghost_parts.lua (dev test): the friend's body, as built in a FIRST-person game, shows the same mesh parts as the
-- third-person Ethan it stands for. Playtest 2026-11-29: the owner (third person) seen by the friend (first person)
-- had the hood clipping through the jacket - the body there had every part of ch01_1201_UpperBody on, while the
-- third-person player has parts 3, 4, 6, 10 off (and LowerBody 4, 5, 6; LHand 0, 2, 3), read from bot A in third
-- person at Chapter2_2 (snip/_partscount.lua). GP_WANT overrides the expected off-lists ("1201:3,4,6,10 ...").
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local want_s = GP_WANT or "1201:3,4,6,10 1202:4,5,6 1220: 1240: 1250: 1260:0,2,3"
local want = {}
for key, list in want_s:gmatch("(%d+):([%d,]*)") do want[key] = list end
local root = coop8_ghost_body and coop8_ghost_body()
if not root then return "SKIP: no friend's body built here" end
local got, bad = {}, {}
local function visit(go, depth)
    if depth > 3 then return end
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local p = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
    local key = p and p:match("/(%d%d%d%d)/ch01_%d+_[^/]+%.mesh$")
    if key then
        local off = {}
        for i = 0, 63 do if safe(m.call, m, "getPartsEnable", i) == false then off[#off + 1] = tostring(i) end end
        got[key] = table.concat(off, ",")
    end
    local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
    while ch do
        local cg = safe(ch.call, ch, "get_GameObject")
        if cg then visit(cg, depth + 1) end
        ch = safe(ch.call, ch, "get_Next")
    end
end
visit(root, 0)
local keys = {}
for k in pairs(want) do keys[#keys + 1] = k end
table.sort(keys)
local s = {}
for _, k in ipairs(keys) do
    if got[k] ~= want[k] then bad[#bad + 1] = k end
    s[#s + 1] = string.format("%s off={%s} want={%s}", k, tostring(got[k]), want[k])
end
return (#bad == 0 and "PASS" or "FAIL") .. " friend's body parts here: " .. table.concat(s, "; ")
