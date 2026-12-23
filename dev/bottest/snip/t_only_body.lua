-- t_only_body.lua (dev test): a kind with one body in its pool (Rose's doll, em1800) walks from spawn point to spawn point: the
-- game suspends it at one (never killed, never finished) and the same body comes out at the next. On the friend's word for the
-- next, ours is put back first, or the next waits for its body for good (bots 2026-12-22). Fake spawn points.
local E = coop8_enemies
if not E.spawn_here or not coop8_enemies_body_rule or not E.bodies_of or not E.is_out then return "FAIL not there yet" end
local out, bad = {}, 0
local function check(n, ok, got) if not ok then bad = bad + 1 end out[#out + 1] = (ok and "PASS " or "FAIL ") .. n .. " | " .. tostring(got) end
-- the rule: age = s since our own story brought the holder out (nil: it was the friend's word)
check("the friend's word: taken", coop8_enemies_body_rule(nil, true) == "take" and coop8_enemies_body_rule(nil, false) == "take")
check("ours came out long ago: taken", coop8_enemies_body_rule(5, true) == "take")
check("both moved it at once: the host keeps", coop8_enemies_body_rule(0.5, true) == "keep", coop8_enemies_body_rule(0.5, true))
check("both moved it at once: the guest follows", coop8_enemies_body_rule(0.5, false) == "take")
-- (review 2026-12-22) a guest whose own story runs later isn't let pull her back; and never out of a grab
check("a spot our story has left: the host keeps", coop8_enemies_body_rule(60, true, true) == "keep", coop8_enemies_body_rule(60, true, true))
check("a spot our story has left: the guest follows", coop8_enemies_body_rule(60, false, true) == "take")
check("while she holds our player: later", coop8_enemies_body_rule(nil, false, false, true) == "wait", coop8_enemies_body_rule(nil, false, false, true))
local wr = coop8_enemies_word_rule
if not wr or not E.own_spot then return "FAIL the word rule isn't there yet" .. string.char(10) .. table.concat(out, string.char(10)) end
check("two players: every word is heard", wr(true, false, false, false) == true)
check("3-4 players, a guest: the host's word", wr(true, true, false, true) == true)
check("3-4 players, a guest: not another guest's", wr(true, true, false, false) == false)
check("3-4 players, the host hears a guest", wr(true, true, true, false) == true)
check("3-4 players, a kind with more bodies: everyone's", wr(false, true, false, false) == true)
-- (second review 2026-12-22) only the kind that walks: others with one body (em1600) have separate fights, and lost a live one
if not E.one_body or not coop8_enemies_body_ask or not coop8_enemies_body_relay then return "FAIL the second review's rules aren't there yet" .. string.char(10) .. table.concat(out, string.char(10)) end
do
    local was = E.bodies_of
    local n = 1
    E.bodies_of = function() return n end
    check("the doll, one body", E.one_body("t/em1800_SpawnInfo_1") == true) check("another kind with one body", E.one_body("t/em1600_SpawnInfo_1") == false)
    n = nil check("the doll, her pool not seen yet (a load)", E.one_body("t/em1800_SpawnInfo_1") == true)
    n = 8 check("the doll with more bodies", E.one_body("t/em1800_SpawnInfo_1") == false)
    E.bodies_of = was
end
check("a guest's re-sync: the host with none out takes it", coop8_enemies_body_ask(true, true, false) == true)
check("... with one out keeps its own", coop8_enemies_body_ask(true, true, true) == false)
check("... a guest doesn't answer it", coop8_enemies_body_ask(false, true, false) == false)
check("... nor for another kind", coop8_enemies_body_ask(true, false, false) == false)
check("3-4 players, the host elsewhere: it passes a guest's word on", coop8_enemies_body_relay(true, true, true, false) == true)
check("... not when it is there (it says so itself)", coop8_enemies_body_relay(true, true, true, true) == false)
check("... nor with two players", coop8_enemies_body_relay(true, false, true, false) == false)
check("... nor a guest", coop8_enemies_body_relay(true, true, false, false) == false)
local st = sdk.find_type_definition("app.Spawn.SpawnStateName")
local none = st:get_field("NoneHash"):get_data(nil)
local function point(spawned, body, done)
    local p = { calls = {} }
    p.info = { get_field = function(_, f) if f == "CurrentStateHash" then return none end end }
    p.info.call = function(_, m) p.calls[#p.calls + 1] = m if m == "get_isSpawned" then return spawned end if m == "get_isCompleted" then return done == true end end
    p.inst = body and {} or nil
    p.did = function(m) for _, c in ipairs(p.calls) do if c == m then return true end end return false end
    return p
end
local live, bodies, tracked, t = E.live, E.bodies_of, E.tracked, E.spawn_t
local OLD, NEW, OTHER = "t_body/em1800_SpawnInfo_1", "t_body/em1800_SpawnInfo_2", "t_body/em1810_SpawnInfo_1"
local function run(n, holder, dead)
    local a, b, c = holder or point(true, true), point(false, false), point(true, true)
    E.live = { [OLD] = a, [NEW] = b, [OTHER] = c }
    E.tracked = { [OLD] = { dead = dead == true } }
    E.bodies_of = function() return n end
    local ok, err = pcall(E.spawn_here, NEW, b, "dev test")
    E.spawn_retry[NEW], E.spawn_applying[NEW], E.appear[NEW] = nil, nil, nil
    return ok and a or { did = function() return "error: " .. tostring(err) end }, b, c
end
local a, b, c = run(1)
check("one body: the old spot is put back", a.did("requestSuspend") == true, a.did("requestSuspend"))
check("one body: the new spot is asked for", b.did("requestSpawn") == true)
check("another kind isn't touched", not c.did("requestSuspend"))
a, b = run(8)
check("a kind with more bodies: nobody is put back", a.did("requestSuspend") == false, a.did("requestSuspend"))
check("... and the new one asked for", b.did("requestSpawn") == true)
a = run(1, nil, true)
check("one lying dead isn't put back", a.did("requestSuspend") == false, a.did("requestSuspend"))
a = run(1, point(true, true, true))
check("nor a finished one", a.did("requestSuspend") == false, a.did("requestSuspend"))
a = run(1, point(true, false))
check("nor one suspended already", a.did("requestSuspend") == false, a.did("requestSuspend"))
E.spawn_retry[OLD], E.spawn_retry[OTHER] = { n = 0, t = 0 }, { n = 0, t = 0 }
run(1, point(true, false))
check("an older spot still asked for: no more", E.spawn_retry[OLD] == nil, E.spawn_retry[OLD])
check("another kind's is", E.spawn_retry[OTHER] ~= nil)
E.spawn_retry[OLD] = { n = 0, t = 0 }
run(8, point(true, false))
check("more bodies: the older one is still asked for", E.spawn_retry[OLD] ~= nil)
E.spawn_retry[OLD], E.spawn_retry[OTHER] = nil, nil
E.pending_spawn[OLD], E.pending_spawn[OTHER] = 1, 1
run(1, point(true, false))
check("an older word still waiting: dropped", E.pending_spawn[OLD] == nil, E.pending_spawn[OLD])
check("another kind's waits on", E.pending_spawn[OTHER] ~= nil)
E.pending_spawn[OLD], E.pending_spawn[OTHER] = nil, nil
-- the spots our own story has been to
E.left, E.been = {}, {}
E.own_spot("t/em1800_a") E.own_spot("t/em1800_b")
check("our story went a -> b: a is left", E.left.em1800["t/em1800_a"] == true) check("... b isn't", not E.left.em1800["t/em1800_b"])
E.own_spot("t/em1800_a")
check("our story went back to a: a isn't left", not E.left.em1800["t/em1800_a"]) check("... b is", E.left.em1800["t/em1800_b"] == true)
E.left, E.been = {}, {}
-- one-body kinds: a scene's own actor by Rose's names (c<chapter>e<scene>) is left to each game's scene
local ACT = "c10_2_5_EnemySet_01/em1800_SpawnInfo_c102e210_00"
check("Rose's scene actor known by its name", E.scene_spot(ACT) == true and E.scene_spot(OLD) == false)
E.bodies_of = function() return 1 end
local act, nx = point(true, true), point(false, false)
E.live = { [ACT] = act, [NEW] = nx } E.tracked = {}
pcall(E.spawn_here, NEW, nx, "dev test") E.spawn_retry[NEW], E.spawn_applying[NEW], E.appear[NEW] = nil, nil, nil
check("a scene's actor isn't put back", act.did("requestSuspend") == false)
act = point(false, false) E.live = { [ACT] = act }
pcall(E.spawn_here, ACT, act, "dev test") E.spawn_retry[ACT], E.spawn_applying[ACT], E.appear[ACT], E.no_force[ACT] = nil, nil, nil, nil
check("a scene's actor isn't brought out on a word", act.did("requestSpawn") == false)
-- held: the word waits
local l0 = E.layer0
E.layer0 = function() return { call = function(_, m) return m == "get_Jacked" end } end
a, b = run(1)
check("she holds our player: not put back", a.did("requestSuspend") == false) check("... and the word waits", E.pending_spawn[NEW] ~= nil)
check("... nothing asked", b.did("requestSpawn") == false)
E.layer0, E.pending_spawn[NEW] = l0, nil
-- one still being brought out (its body in hand): not put back mid-way
-- (the game's states, bots: SpawnSetup / SpawnWait with a body and isSpawned false = coming out; FinishWait, isSpawned true = standing there)
local function in_state(name, spawned)
    local h, v = point(spawned, true), st:get_field(name):get_data(nil)
    h.info.get_field = function(_, f) if f == "CurrentStateHash" then return v end end
    return h
end
a = run(1, in_state("FinishWaitHash", true))
check("one standing there: put back", a.did("requestSuspend") == true, a.did("requestSuspend"))
E.pending_spawn[NEW] = nil
a, b = run(1, in_state("SpawnSetupHash", false))
check("still coming out: not put back yet", a.did("requestSuspend") == false) check("... the word waits", E.pending_spawn[NEW] ~= nil)
E.pending_spawn[NEW] = nil
-- the host counts the spots it followed a friend to as well (its own steps there then do nothing: already out)
E.left, E.been = {}, {}
E.own_spot(OLD) run(1)
local sent, say = {}, coop8_send_event
coop8_send_event = function(m) sent[#sent + 1] = m end
run(1)
coop8_send_event = say
if coop8_is_host_now() then check("host: having followed, it says where she is (two words that crossed)", sent[1] == "espawn " .. NEW, sent[1])
else check("guest: having followed, it says nothing", #sent == 0, sent[1]) end
if coop8_is_host_now() then check("host: the spot followed from is left", (E.left.em1800 or {})[OLD] == true)
else check("guest: only its own story's spots count", (E.left.em1800 or {})[OLD] == nil) end
E.left, E.been = {}, {}
E.bodies_of = function() return 1 end
check("suspended: not out", E.is_out(NEW, point(true, false)) == false)
check("with its body: out", E.is_out(NEW, point(true, true)) == true)
check("finished: as the game says", E.is_out(NEW, point(true, false, true)) == true)
E.bodies_of = function() return 8 end
check("a kind with more bodies: as the game says", E.is_out(NEW, point(true, false)) == true)
E.live, E.bodies_of, E.tracked, E.spawn_t = live, bodies, tracked, t
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
