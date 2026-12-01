-- t_enemy_jaw_retry.lua (dev test, runner side): an enemy's joints (the held pose's and the jaw sent with every line)
-- are looked up once and kept; a lookup that found none - a body not set up yet - is looked up again a second later,
-- not kept for good (2026-12-01: in one suite run one copy's jaw was 11 degrees off the real one's for 30 s, as a copy
-- gets with no jaw in its lines; a lycan whose first lookup failed would send none for its whole life).
-- Needs an enemy this game runs, out in the world. Its lookup is made to look failed (every joint "none"), due again
-- now; 1.5 s later this game's enemy lines (the snapshot provider's) are read.
-- PASS: that enemy's line carries its jaw (" J:...") again.
local id, e
for k, x in pairs(coop8_enemies.tracked) do
    if not x.dead and not coop8_enemies.puppets[k] and x.ep_j then
        local ok, p = pcall(function() return x.go:call("get_Transform"):call("get_Position") end)
        if ok and p and p.y > -90 then id, e = k, x break end
    end
end
if not id then return "SKIP no enemy this game runs here with its joints looked up" end
local n = #e.ep_j
for i = 1, n do e.ep_j[i] = false end
e.ep_j_retry = os.clock()
local ME = { t0 = os.clock() }
TJR = ME
re.on_frame(function()
    if TJR ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 1.5 then return end
    local line = nil
    for _, prov in ipairs(coop8_snapshot_providers or {}) do
        local ok, lines = pcall(prov, os.clock())
        for _, l in ipairs(ok and lines or {}) do
            if l:sub(1, 3 + #id) == "e " .. id .. " " then line = l end
        end
    end
    if not line then ME.result = "SKIP " .. id .. " wasn't in this game's lines any more (taken over, or gone)" return end
    local has = line:find(" J:", 1, true) ~= nil
    ME.result = (has and "PASS " or "FAIL ") .. id:match("SpawnInfo_(.+)$") .. ": its line " .. (has and "carries its jaw again" or "has no jaw (the failed lookup kept)")
end)
return "running: " .. id .. "'s joints made to look not found"
