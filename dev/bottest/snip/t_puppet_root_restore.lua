-- t_puppet_root_restore.lua (dev test, follower side): while an enemy is a copy its MoveController is made a copy's -
-- its clip doesn't move it (RootPositionScale / RootRotationScale 0) and it isn't pushed out of what it overlaps
-- (_IsAdjust / _IsSubAdjust off) - and when this game runs it again (released: its AI back) they are put back as they
-- were; left like a copy's, the lycan would walk on the spot under its own AI (2026-12-01). And a copy whose saved
-- "as it was" are a copy's own values (a copy before it that was never given back - review 2026-12-01) gets the game's
-- usual ones back instead: root motion 1.0, adjust on.
-- Needs two enemies the friend's game runs here (one is enough for the first part). Releases every copy
-- (coop8_enemies_release_all, as a script reload does); the friend's next lines make them copies again.
-- PASS: before, the first copy's four fields are 0, 0, false, false; right after the release each is what it was before
-- the copy was taken (pp.root), and the copy is gone from coop8_enemies.puppets; the second copy, its saved values set
-- to a copy's, is released with RootPositionScale 1.0, RootRotationScale 1.0, _IsAdjust true.
local NAMES = { "RootPositionScale", "RootRotationScale", "_IsAdjust", "_IsSubAdjust" }
local WANT = { 0.0, 0.0, false, false }
local cands = {}
for k, p in pairs(coop8_enemies.puppets) do
    if p.root and p.mc and p.e == coop8_enemies.tracked[k] then cands[#cands + 1] = k end
end
table.sort(cands)
if #cands == 0 then return "SKIP no copy whose MoveController is a copy's yet (the friend's game runs no enemy here)" end
local id, id2 = cands[1], cands[2]
local pp, pp2 = coop8_enemies.puppets[id], id2 and coop8_enemies.puppets[id2]
local mc, mc2 = pp.mc, pp2 and pp2.mc
local orig = {}
for i = 1, #NAMES do orig[i] = pp.root[i] end
-- (originals equal to a copy's are themselves put back as the game's usual values: the first copy's expected result)
local function expected(i, v) if v == nil or v == WANT[i] then return ({ 1.0, 1.0, true, false })[i] end return v end
local before, ok_before = {}, true
for i, n in ipairs(NAMES) do
    before[i] = mc:get_field(n)
    if before[i] ~= WANT[i] then ok_before = false end
end
if pp2 then pp2.root = { 0.0, 0.0, false, false } end
coop8_enemies_release_all()
local after, ok_after = {}, true
for i, n in ipairs(NAMES) do
    after[i] = mc:get_field(n)
    if after[i] ~= expected(i, orig[i]) then ok_after = false end
end
local gone = coop8_enemies.puppets[id] == nil
local function show(t) local o = {} for i = 1, #NAMES do o[i] = NAMES[i] .. "=" .. tostring(t[i]) end return table.concat(o, " ") end
local ok_bad, bad_show = true, "no second copy (not checked)"
if mc2 then
    local got = {}
    for i, n in ipairs(NAMES) do got[i] = mc2:get_field(n) end
    ok_bad = got[1] == 1.0 and got[2] == 1.0 and got[3] == true
    bad_show = "second, saved as a copy's: released " .. show(got)
end
return ((ok_before and ok_after and gone and ok_bad) and "PASS " or "FAIL ") .. id:match("SpawnInfo_(.+)$")
    .. ": as a copy " .. show(before) .. " | released " .. show(after) .. " | was " .. show(orig) .. " | gone from the copies: " .. tostring(gone)
    .. " | " .. bad_show
