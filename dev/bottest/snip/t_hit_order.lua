-- t_hit_order.lua (dev test, pure): with 3 or 4 players one hit counts once in every game, in whatever order the words come (a friend's word whose
-- health already had another friend's hit in it came before that hit's own word: taken off twice; owner 2026-12-27 "Fix both").
-- The games here are the mod's own rules (coop8_enemies_order, _word, _hear, _wait, _land), the way between them is made up.
local bad, n = {}, 0
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local O, W, H, Q, L = coop8_enemies_order, coop8_enemies_word, coop8_enemies_hear, coop8_enemies_wait, coop8_enemies_land
if not (O and W and H and Q and L) then return "FAIL coop8_enemies_order / _word / _hear / _wait missing" end
local ID = "c02_1_Barn_01/em1240_SpawnInfo_I"
local function game(name) return { name = name, hp = 1000, o = O(name) } end
local function land(g) return function(w) g.hp = L(g.hp, nil, w.hp, w.did) or g.hp end end
local function hit(g, d) g.hp = g.hp - d return { W(g.o, ID, true), string.format("ehd %s %.1f", ID, d), string.format("ehp %s %.1f", ID, g.hp) } end
local function tell(g) return { W(g.o, ID, false), string.format("ehp %s %.1f", ID, g.hp) } end
local function get(g, from, words, now) for _, t in ipairs(words) do H(g.o, t, from, now, land(g)) end end
-- C hits, B hears it and hits: A hears B first
local A, B, C = game("a"), game("b"), game("c")
local c1 = hit(C, 100) get(B, 1, c1, 0) want("B has C's", B.hp, 900)
local b1 = hit(B, 50) get(A, 1, b1, 0) want("A waits for C's", A.hp, 1000)
get(A, 2, c1, 0.1) want("A: both, once", A.hp, 850) get(C, 1, b1, 0.1) want("C: both, once", C.hp, 850)
-- the same with a hit of A's own that nobody knew
A, B, C = game("a"), game("b"), game("c")
c1 = hit(C, 100) get(B, 1, c1, 0) b1 = hit(B, 50) local a1 = hit(A, 30) get(A, 1, b1, 0) get(A, 2, c1, 0.1)
get(B, 2, a1, 0.1) get(C, 1, a1, 0.1) get(C, 2, b1, 0.1)
want("all three: A", A.hp, 820) want("all three: B", B.hp, 820) want("all three: C", C.hp, 820)
-- C's word is lost for long: B's isn't kept waiting for good, and C's, late, isn't taken off again
A, B, C = game("a"), game("b"), game("c")
c1 = hit(C, 100) get(B, 1, c1, 0) b1 = hit(B, 50) get(A, 1, b1, 0) Q(A.o, 0.5, land(A)) want("still waiting", A.hp, 1000)
Q(A.o, 1.2, land(A)) want("waited long enough", A.hp, 850) get(A, 2, c1, 1.5) want("late: not twice", A.hp, 850)
local c2 = hit(C, 10) get(A, 2, c2, 1.6) want("C's next counts", A.hp, 840)
-- B's later words don't pass the one that waits
A, B, C = game("a"), game("b"), game("c")
c1 = hit(C, 100) get(B, 1, c1, 0) b1 = hit(B, 50) local b2 = hit(B, 20) get(A, 1, b1, 0) get(A, 1, b2, 0.01) want("both wait", A.hp, 1000)
get(A, 2, c1, 0.1) want("then both land", A.hp, 830)
-- B's whole health told (a join) with C's hit in it
A, B, C = game("a"), game("b"), game("c")
c1 = hit(C, 100) get(B, 1, c1, 0) get(A, 1, tell(B), 0) get(A, 2, c1, 0.1) want("a join's word: once", A.hp, 900)
-- two friends' words between each other: neither one's damage is lost
A, B, C = game("a"), game("b"), game("c")
b1, c1 = hit(B, 50), hit(C, 100)
for i = 1, 3 do H(A.o, b1[i], 1, 0, land(A)) H(A.o, c1[i], 2, 0, land(A)) end want("mixed: both count", A.hp, 850)
-- (review 2026-12-27) a boss counted by hits alone (Lady Dimitrescu's last form: coop8_enemies_part_hit takes only what a friend did): nothing
-- waits, and a hit is never "had already", however late
local function part(g) return function(w) g.hp = coop8_enemies_part_hit(g.hp, nil, w.hp, w.did, true) or g.hp end end
local function getp(g, from, words, now) for _, t in ipairs(words) do H(g.o, t, from, now, part(g), true) end end
A, B, C = game("a"), game("b"), game("c")
c1 = hit(C, 100) getp(B, 1, c1, 0) b1 = hit(B, 50) getp(A, 1, b1, 0) want("counted by hits: at once", A.hp, 950)
getp(A, 2, c1, 1.5) want("counted by hits: a late one too", A.hp, 850)
-- a joiner is told a damaged enemy's health: at once, and the numbers in it are known from then on
A, B, C = game("a"), game("b"), game("c")
c1 = hit(C, 100) get(B, 1, c1, 0) b1 = hit(B, 50) get(C, 1, b1, 0)
local J = game("j") get(J, 1, tell(B), 0) want("a join's word doesn't wait", J.hp, 850)
c2 = hit(C, 10) get(J, 2, c2, 0.1) want("... nor the next hit after it", J.hp, 840)
-- a hit of the joiner's own right after it isn't lost
local j1 = hit(J, 5) get(B, 3, j1, 0.2) get(B, 2, c2, 0.2) want("the joiner's own hit", B.hp, 835)
-- another enemy's word isn't what is waited for
A = game("a") local X = "other/em1"
H(A.o, "ehn " .. X .. " c 7", 2, 0, land(A)) H(A.o, "ehd " .. X .. " 5.0", 2, 0, function() end) H(A.o, "ehp " .. X .. " 995.0", 2, 0, function() end)
H(A.o, "ehn " .. ID .. " b 1 c:6", 1, 0, land(A)) H(A.o, "ehd " .. ID .. " 50.0", 1, 0, land(A)) H(A.o, "ehp " .. ID .. " 850.0", 1, 0, land(A)) want("waits for this enemy's", A.hp, 1000)
-- games before v0.8.1, and two players: no order words, all as before
A = game("a") H(A.o, "ehd " .. ID .. " 100.0", 1, 0, land(A)) H(A.o, "ehp " .. ID .. " 900.0", 1, 0, land(A)) want("no order word", A.hp, 900)
H(A.o, "ehp " .. ID .. " 700.0", 1, 0, land(A)) want("a health alone", A.hp, 700)
want("not one of these words", H(A.o, "ekill " .. ID, 1, 0, land(A)), false)
-- every order the six ways can bring (B->A, C->A, A->B, C->B, A->C, B->C), each way in its own order: three players, two hits each, one end
local seed = 7 local function rnd(k) seed = (seed * 16807) % 2147483647 return seed % k + 1 end
local wrong = 0
for _ = 1, 400 do
    local g = { game("a"), game("b"), game("c") } local way, left, all = {}, { 2, 2, 2 }, 0
    for i = 1, 3 do for j = 1, 3 do if i ~= j then way[#way + 1] = { i = i, j = j, q = {} } end end end
    local t = 0
    for _ = 1, 400 do
        t = t + 0.001
        local r = rnd(9)
        if r <= 3 then if left[r] > 0 then left[r] = left[r] - 1 local d = rnd(9) * 10 all = all + d local ws = hit(g[r], d) for _, w in ipairs(way) do if w.i == r then w.q[#w.q + 1] = ws end end end
        else local w = way[r - 3] local ws = table.remove(w.q, 1) if ws then get(g[w.j], w.i, ws, t) end end
    end
    for _, w in ipairs(way) do while #w.q > 0 do get(g[w.j], w.i, table.remove(w.q, 1), t) end end
    for i = 1, 3 do if math.abs(g[i].hp - (1000 - all)) > 0.01 then wrong = wrong + 1 break end end
end
want("400 fights in any order: wrong ends", wrong, 0)
return #bad == 0 and "PASS " .. n .. " checks" or ("FAIL " .. table.concat(bad, "; "))
