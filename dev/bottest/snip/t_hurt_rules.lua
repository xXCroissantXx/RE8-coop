-- t_hurt_rules.lua (dev test): the friend's damage put on an enemy never gets stuck on it, and a copy whose own move was played over can
-- act once this game runs it (Heisenberg's mech fight froze for good both ways; bots 2026-12-23).
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local S, N, X = coop8_enemies_spot_needed, coop8_enemies_hit_stuck, coop8_enemies_move_stale
if not (S and N and X and coop8_enemies_hurt) then return "FAIL coop8_enemies_spot_needed / _hit_stuck / _move_stale / _hurt missing" end
want("Heisenberg's code asks for the spot hit", S("app.Em1310.Em1310Core"), true)
want("a lycan's doesn't", S("app.Em1040.Em1040Core"), false)
want("nothing known", S(nil), false)
want("still on it half a second later", N(true, 100, 100.5), true)
want("just put on", N(true, 100, 100.1), false)
want("used up", N(false, 100, 100.5), false)
want("never put on", N(true, nil, 100.5), false)
--   X(ended, held by an event, dead, the move's bank, its clip, the bank and the clip playing)
want("the friend's clip plays over its move", X(false, false, false, 30, 8000, 0, 5001), true)
want("the same clip in another bank", X(false, false, false, 30, 8000, 0, 8000), true)
want("its own clip plays", X(false, false, false, 30, 8000, 30, 8000), false)
want("already over", X(true, false, false, 30, 8000, 0, 5001), false)
want("held by a grab", X(false, true, false, 30, 8000, 0, 5001), false)
want("dead", X(false, false, true, 30, 8000, 0, 5001), false)
want("a move without a clip", X(false, false, false, nil, nil, 0, 5001), false)
want("nothing known playing", X(false, false, false, 30, 8000, nil, nil), false)
-- Heisenberg's form follows his health only in his own damage code; his health set by the mod (the friend's hit did nothing here) left it
-- behind, and his finale never came (bots 2026-12-23)
local D = coop8_enemies_form_due
if not D then return "FAIL coop8_enemies_form_due missing" end
--   D(his form, the one his health asks for, a copy or dead, since when it has been so, now)
want("in step", D(1, 1, false, nil, 10), nil)
want("behind: noted", D(1, 2, false, nil, 10), "wait")
want("his own code may still do it", D(1, 2, false, 9.5, 10), "wait")
want("a second on: moved", D(1, 2, false, 8.9, 10), "move")
want("a copy: the friend's game's", D(1, 2, true, 8.9, 10), nil)
want("never back", D(2, 1, false, 8.9, 10), nil)
want("not readable", D(nil, 1, false, 8.9, 10), nil)
-- and one it was still in as we took it back, its own clip playing, played out: never marked as over (his change to form 2, bots 2026-12-23)
local O = coop8_enemies_move_over
if not O then return "FAIL coop8_enemies_move_over missing" end
--   O(ended, held by an event, the clip's frame, its last, at the end since, now)
want("still playing", O(false, false, 420, 600, nil, 10), nil)
want("at its end: noted", O(false, false, 600, 600, nil, 10), "wait")
want("the game may still end it", O(false, false, 599.6, 600, 9.5, 10), "wait")
want("a second on: over", O(false, false, 600, 600, 8.9, 10), "end")
want("ended by the game", O(true, false, 600, 600, 8.9, 10), nil)
want("held by a grab", O(false, true, 600, 600, 8.9, 10), nil)
want("no clip", O(false, false, 0, 0, 8.9, 10), nil)
-- not at the very moment it is taken back: its AI, just switched on, never saw the end (bots 2026-12-23: he stood on with his move over)
local G = coop8_enemies_move_grace
if not G then return "FAIL coop8_enemies_move_grace missing" end
want("just taken back", G(10.0, 10.2), false)
want("half a second on", G(10.0, 10.6), true)
-- a grab that got cut off (his blade-lock on B's mech began as A's shot took him over: held in it, his own AI stayed off for good)
local C = coop8_enemies_grab_cut or function() return "missing" end
want("grab: none", C(false, false, 10.0, 20.0), false)
want("grab: just begun", C(true, false, 10.0, 10.5), false)
want("grab: held by nobody for a second", C(true, false, 10.0, 11.1), true)
want("grab: playing", C(true, true, 10.0, 20.0), false)
-- (never handed over: the friend's hit broke it off for the player only; given a little longer)
want("grab: ours all along, a second", C(true, false, 10.0, 11.5, true), false)
want("grab: ours all along, two", C(true, false, 10.0, 12.1, true), true)
-- Heisenberg changes sides seldom, and never near his turning points (each change cuts into his script; bots 2026-12-23)
local V = coop8_enemies_may_change or function() return "missing" end
want("change: any other enemy", V(false, 10, nil, 0.1), true)
want("change: another boss, just changed", V(false, 10, nil, 4, true), false)
want("change: another boss, a while on", V(false, 10, nil, 11, true), true)
local B8 = coop8_enemies_is_boss or function() return "missing" end
want("boss: Miranda", B8("c03_2_EnemySet_Miranda/em1320_SpawnInfo", 30000), true)
want("boss: by its health (Rose's)", B8("c10_1_EnemySet_01/em1600_SpawnInfo_00", 12000), true)
want("boss: Angie (stabs, no script to cut: her prompt is only up in the game that runs her)", B8("c02_3_EnemySet_Event_90/em1370_SpawnInfo_Event_00", 1000), false)
local SB = coop8_enemies_stab_rule or function() return "missing" end
want("stab: the friend's counts here", SB(1, 2), 2)
want("stab: ours is as far", SB(2, 2), nil)
want("stab: ours is further", SB(3, 2), nil)
want("stab: the last", SB(3, 4), 4)
want("stab: out of range", SB(1, 9), nil)
want("stab: no number", SB(1, nil), nil)
want("stab: none known here", SB(nil, 2), nil)
want("boss: a lycan", B8("x/em1240_SpawnInfo_O_01", 1200), false)
want("boss: health unknown", B8("x/em1240_SpawnInfo_O_01", nil), false)
want("change: him, just changed", V(true, 80000, 9000, 5), false)
want("change: him, a while on", V(true, 80000, 9000, 21), true)
want("change: him, near his stop", V(true, 16000, 9000, 60), false)
want("change: him, on foot", V(true, 9000, 9000, 60), false)
want("change: him, health unknown", V(true, nil, 9000, 60), false)
-- read from a real enemy when one is out: a wrong name reads as nothing, and the rules above never came to use (2026-12-23)
for id, e in pairs(coop8_enemies.tracked or {}) do
    if not e.dead and e.up then
        local ok, a, info, l = pcall(coop8_enemies.own_move or error, e)
        if not ok or (a and not (info and info:get_field("MotionID") and a:get_field("IsActionEnd") ~= nil)) then bad[#bad + 1] = "a real enemy's move isn't read: " .. id .. " " .. tostring(a) end
        local gk, g = pcall(coop8_enemies.in_own_grab or error, e)
        if not gk or type(g) ~= "boolean" then bad[#bad + 1] = "a real enemy's grab isn't read: " .. id .. " " .. tostring(g) end
        if ok and e.up:call("get_actionUpdater"):get_field("CurrentAction") and not a then bad[#bad + 1] = "its move reads as nothing: " .. id end
        break
    end
end
-- Rose's last boss: her finale stays where it began (bots 2026-12-23: she went over in the middle of it and it never went on)
local FS = coop8_enemies_finale_side or function() return "missing" end
want("no finale", FS(false, nil, true), nil)
want("began here", FS(true, nil, false), "ours")
want("began there", FS(false, 1, true), "theirs")
want("both at once: the host's", FS(true, 1, true), "ours")
want("both at once: the host's, seen by the guest", FS(true, 1, false), "theirs")
do
    local r = { cur = 1, t = 0, pin = 1 }
    coop8_enemies_assign(r, { [0] = { d = 1 }, [1] = { d = 60, heard = 100 }, [2] = { d = 5, heard = 100 } }, 100)
    want("four players: stays with the one it began at", r.cur, 1)
    r.claim = { who = 2, t = 100 } coop8_enemies_assign(r, { [0] = { d = 1 }, [1] = { d = 60, heard = 100 }, [2] = { d = 5, heard = 100 } }, 100.1)
    want("four players: also when another shoots her", r.cur, 1)
end
-- whose finale it is, as heard (review 2026-12-24): the first word stands while it is repeated; one that went quiet doesn't hold a new fight
local FH = coop8_enemies_finale_heard or function() return "missing" end
want("heard first", FH(nil, nil, 2, 100), 2)
want("another's while it is repeated: the first stands", FH(1, 95, 2, 100), 1)
want("the first went quiet: the new one's", FH(1, 80, 2, 100), 2)
want("repeated by the same", FH(1, 95, 1, 100), 1)
local FL = coop8_enemies_finale_holds or function() return "missing" end
want("just heard: holds", FL(100, 105), true)
want("not repeated for long: over", FL(100, 131), false)
want("never heard", FL(nil, 100), false)
-- Lady Dimitrescu's last form: she goes by the part of the tower her own game's player has reached (bots 2026-12-24: one player went in, the
-- game of the other, still on the stairs, ran her, and she did nothing)
local PN, PS = coop8_enemies_part_of or function() return "missing" end, coop8_enemies_part_side or function() return "missing" end
want("the stairs", PN(3773451456), 1)
want("the walk round the tower", PN(3695577510), 2)
want("the top", PN(1970939011), 5)
want("not her fight yet", PN(0), nil)
want("both on the stairs: the usual rules", PS(1, { [1] = { n = 1, t = 100 } }, 101), nil)
want("we are further", PS(2, { [1] = { n = 1, t = 100 } }, 101), "ours")
want("we are further, the friend said nothing", PS(2, {}, 101), nil)
want("they are further", PS(1, { [1] = { n = 2, t = 100 } }, 101), "theirs")
want("... which friend", select(2, PS(1, { [1] = { n = 2, t = 100 }, [2] = { n = 4, t = 100 } }, 101)), 2)
want("ours not known", PS(nil, { [1] = { n = 2, t = 100 } }, 101), "theirs")
want("not said again for long", PS(1, { [1] = { n = 2, t = 60 } }, 101), nil)
-- how far she is in a part goes over with her (bots 2026-12-24: each game kept its own count, so a change of sides put her back, and she was
-- at 0 health before she ever broke the tower; at 0 both games took her for dead, which she can't be before the top)
local PH, PM, PK = coop8_enemies_part_hit or function() return "missing" end, coop8_enemies_part_raise or function() return "missing" end, coop8_enemies_part_keeps or function() return "missing" end
want("a friend's hit: theirs taken off ours, whatever their own count", PH(5000, nil, 1200, 300, false), 4700)
want("while another lands", PH(5000, 4800, 1200, 300, false), 4500)
want("she can't die yet", PH(200, nil, 0, 300, false), 1)
want("at the floor a hit still counts", PH(1, nil, 0, 300, false), 1)
want("she can now", PH(200, nil, 0, 300, true), 0)
want("their word without a hit: only downwards", PH(5000, nil, 4000, nil, false), 4000)
want("... nothing to do", PH(5000, nil, 6000, nil, false), nil)
want("lifted there for her next step", PM(1000, 5000, 0.1), 5000)
want("a hit of ours is on its way: not healed back", PM(4800, 5000, 0.1), nil)
want("quiet: the same again", PM(4800, 5000, 3), 5000)
want("lower there, all quiet: theirs", PM(5000, 4000, 9), 4000)
want("walking round: she may change sides", PK(0), false)
want("breaking the tower: she stays", PK(2), true)
want("not known", PK(nil), false)
-- the same part, one of them past the flight (review 2026-12-24: the friend's scene over, their game followed ours, which had begun again)
want("level, ours broke the tower: ours", PS(2, { [1] = { n = 2, t = 100, step = 0 } }, 101, 2), "ours")
want("level, theirs did", PS(2, { [1] = { n = 2, t = 100, step = 2 } }, 101, 0), "theirs")
want("both did", PS(2, { [1] = { n = 2, t = 100, step = 2 } }, 101, 2), nil)
want("further up beats it", PS(2, { [1] = { n = 4, t = 100, step = 0 } }, 101, 2), "theirs")
want("the friend began again (Restart): ours", PS(2, { [1] = { n = 0, t = 100 } }, 101, 0), "ours")
local PB = coop8_enemies_part_behind or function() return "missing" end
want("their word from further back isn't taken over", PB(1, -1, 2, 0), true)
want("... nor from before the flight", PB(2, 1, 2, 2), true)
want("the same place: taken over", PB(2, 1, 2, 0), false)
want("from further on: taken over", PB(4, 2, 2, 0), false)
want("nothing known here", PB(1, 0, nil, nil), false)
-- a grab that ending it twice didn't end is taken off the enemy's list
local CF = coop8_enemies_cut_forget or function() return "missing" end
want("first try: ended", CF(nil), false)
want("second: ended again", CF(1), false)
want("third: forgotten", CF(2), true)
-- parked by the game (y = -100), or out in an arena far below (Rose's Executioner: -179; 2026-12-24)
local PO = coop8_enemies_pool or function() return "missing" end
want("in the pool", PO(-100.0), true)
want("in the village", PO(3.0), false)
want("Urias's hall", PO(-66.5), false)
want("the Executioner's arena", PO(-179.2), false)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
