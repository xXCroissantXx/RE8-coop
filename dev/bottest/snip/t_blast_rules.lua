-- t_blast_rules.lua: coop8_blast.lua's rules: which explosions are told to the friends, how, and what a line may hold
local n, bad = 0, {}
local function ok(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(want) end end
-- whose: the player's own (thrown, laid, fired, called in); an enemy's grenade and the level's own go off in each game by themselves
local O = coop8_blast_ours
ok("ours", O("pl1000", nil), true) ok("Chris's", O("pl2100", "wp4400"), true) ok("by the weapon", O(nil, "wp4400"), true) ok("a thrown one", O("ri3042_Inventory", "pl1000"), true)
ok("an enemy's", O("em1240_SpawnInfo", "em1240"), false) ok("nobody's", O(nil, nil), false) ok("a friend's body", O("coop8_friend", nil), false)
-- the line
local L = coop8_blast_line
ok("said", L("dynamite", { x = 1.234, y = -5.678, z = 100 }), "wblast dynamite 1.23 -5.68 100.00")
ok("a kind nobody knows", L("cake", { x = 1, y = 2, z = 3 }), nil) ok("no place", L("dynamite", nil), nil) ok("a broken place", L("dynamite", { x = 0 / 0, y = 0, z = 0 }), nil)
-- heard
local P = coop8_blast_parse
local r = P("wblast missile 1.5 2.5 -3.5") ok("kind", r and r.kind, "missile") ok("z", r and r.z, -3.5)
ok("a kind of a later version", P("wblast cake 1 2 3"), nil) ok("short", P("wblast dynamite 1 2"), nil) ok("which one", (P("wblast dynamite 1 2 3 4") or {}).n, 4) ok("long", P("wblast dynamite 1 2 3 4 5"), nil)
ok("not a number", P("wblast dynamite 1 2 x"), nil) ok("nan", P("wblast dynamite nan 2 3"), nil) ok("far off", P("wblast dynamite 1e30 2 3"), nil) ok("another word", P("wblasts bomb 1 2 3"), nil)
for _, k in ipairs({ "dynamite", "mine", "dynamite", "grenade", "flash", "missile" }) do local q = P(L(k, { x = 1, y = 2, z = 3 })) ok(k .. " there and back", q and q.kind, k) end
-- one in the air or lying there: its number, kind, place and turn; gone without going off (picked up again, a load)
local BL, BP = coop8_blast_fly_line, coop8_blast_fly_parse
ok("in the air", BL(3, "dynamite", { x = 1, y = 2.345, z = -3 }, { w = 1, x = 0, y = 0.5, z = 0 }), "wbomb 3 dynamite 1.00 2.35 -3.00 1.000 0.000 0.500 0.000")
ok("the missile doesn't lie about", BL(3, "missile", { x = 1, y = 2, z = 3 }, { w = 1, x = 0, y = 0, z = 0 }), nil) ok("gone", BL(3, nil), "wbomb 3 gone")
local b = BP("wbomb 3 mine 1 2 3 1 0 0 0") ok("its number", b and b.n, 3) ok("its kind", b and b.kind, "mine") ok("its turn", b and b.qw, 1) ok("its place", b and b.z, 3)
b = BP("wbomb 7 gone") ok("gone, heard", b and b.gone, true) ok("which", b and b.n, 7)
ok("half a line", BP("wbomb 3 mine 1 2 3"), nil) ok("no number", BP("wbomb x mine 1 2 3 1 0 0 0"), nil) ok("no such kind", BP("wbomb 3 cake 1 2 3 1 0 0 0"), nil) ok("an impossible turn", BP("wbomb 3 mine 1 2 3 0 0 0 0"), nil)
-- told when it moved, ten times a second at most; the first time at once
local T = coop8_blast_told
ok("new", T(nil, { x = 0, y = 0, z = 0 }, 5), true) ok("moved, too soon", T({ x = 0, y = 0, z = 0, t = 5 }, { x = 1, y = 0, z = 0 }, 5.05), false)
ok("moved", T({ x = 0, y = 0, z = 0, t = 5 }, { x = 1, y = 0, z = 0 }, 5.11), true) ok("lies still", T({ x = 0, y = 0, z = 0, t = 5 }, { x = 0.01, y = 0, z = 0 }, 9), false)
ok("lies still, said again now and then", T({ x = 0, y = 0, z = 0, t = 5 }, { x = 0, y = 0, z = 0 }, 15.1), true) ok("our launcher's", coop8_blast_ours(nil, "ri3021_Gun"), true) ok("an enemy's", coop8_blast_ours("em1010", nil), false)
-- is there anyone to tell: any of the friends, not only the first (one who leaves leaves a hole in the slots)
do
    local was, one, any = coop8_friends_here, coop8_friend_pos, coop8_blast_anyone or function() end
    coop8_friend_pos = function(_, k) return nil end
    coop8_friends_here = function() return { { k = 2, s = {} } } end ok("friend 1 left, friend 2 is here", any(5), true)
    coop8_friends_here = function() return {} end ok("alone", any(5), false)
    coop8_friends_here = nil ok("no friends in this copy", any(5), false)
    coop8_friends_here, coop8_friend_pos = was, one
end
-- which spare is lent: the one the game takes last (it takes the last of the list first), never one that's lent already
do
    local S = coop8_blast_spare or function() end
    ok("the first of the list", S(4, function() return false end), 0) ok("lent already", S(4, function(i) return i < 2 end), 2)
    ok("none left", S(2, function() return true end), nil) ok("an empty stock", S(0, function() return false end), nil)
end
-- The Mercenaries keeps mines and grenades of its own
do
    local n1, n2 = 0, 0
    for _, w in ipairs(coop8_blast_stocks or {}) do
        if w.stock == "MercenariesBombStock" and w.kind == "mine" then n1 = n1 + 1 end
        if w.stock == "MercenariesGrenadeBombStock" and w.kind == "grenade" and w.of == "MercenariesAdditionalShell" then n2 = n2 + 1 end
    end
    ok("its mines are watched", n1, 1) ok("its grenades are watched", n2, 1)
end
-- the one missile, asked for again while it's lent: the same loan starts over, what it was before is kept (review 2026-12-30: it stayed switched on for good)
local A = coop8_blast_again
ok("the rule is there", A ~= nil, true)
if A then
    local lit = { { key = 5, n = 9, t = 3, was = { false, false }, at = "old" } }
    local e = A(lit, 5, "new") ok("found", e == lit[1], true) ok("from the start", e and e.n, 0) ok("not gone off yet", e and e.t, nil) ok("there", e and e.at, "new")
    ok("as it was before", e and e.was[1], false) ok("one loan", #lit, 1) ok("not lent", A(lit, 6, "new"), nil)
end
do      -- nobody there: our bombs aren't looked at, and the pool gives the same one out again: an old "it blew" kept it from being told (review 2026-12-30)
    local kept, t = coop8_blast_kept or function() return "missing" end, { [5] = { blew = true } }
    ok("somebody is there", kept(t, true), t) local e = kept(t, false) ok("nobody: forgotten", type(e) == "table" and next(e), nil)
end
do      -- a friend in another chapter: their bombs are of another world (review 2026-12-30)
    local was, play, R = coop8_friend_apart, coop8_in_play, coop8_blast
    local line = coop8_blast_fly_line(7, "dynamite", { x = 1, y = 2, z = 3 }, { w = 1, x = 0, y = 0, z = 0 })
    coop8_in_play = function() return true end
    local function air() local c = 0 for _ in pairs(R.air) do c = c + 1 end return c end
    local function say() for _, h in ipairs(coop8_event_handlers) do pcall(h, line, 2) end end
    local a0 = air() coop8_friend_apart = function(k) return k == 2 end say() ok("apart: not shown", air(), a0)
    coop8_friend_apart = function() return false end say() ok("here: shown", air(), a0 + 1)
    for k in pairs(R.air) do if k:find("^2:") then R.air[k] = nil end end coop8_friend_apart, coop8_in_play = was, play
end
return #bad == 0 and "PASS " .. n .. " checks" or ("FAIL " .. table.concat(bad, "; "))
