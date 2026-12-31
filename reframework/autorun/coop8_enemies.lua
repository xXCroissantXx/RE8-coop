-- coop8_enemies.lua: village-coop, shared enemies. Design from Molded Together's coop_enemies.lua (RE7): an enemy
-- that loses health or dies in one player's game does so in the other's, and each enemy is run by one game and
-- followed by the other.
-- RE8 facts (NOTES.md, 2026-11-27):
--   * Every enemy, animal and NPC comes out of an app.Spawn.EnemySpawnInfo component (138 in the village chapter).
--     Its folder name plus its object name ("c02_1_NpcSet_06/em1110_SpawnInfo_NpcSet_06") is saved in the level, so
--     it is the same on both PCs: that is the enemy's id. get_spawnInstance() is the live enemy (or nil); enemies
--     waiting in the pool sit at y = -100.
--   * The live enemy carries app.EnemyUpdater; get_damageController() is an app.DamageController with get_health,
--     get_maxHealth, get_isDead, setHealth(Single, Single) and addManualDamage(GameObject, Single) (which lands on
--     the enemy's next update; the amount must be a float).
-- Events (coop8_ghost.lua's reliable channel):
--   ehp <id> <health>     the enemy's health went down to this
--   ehn <id> <game> <n> [<game>:<n> ...]   just before those, with 3 or 4 players: see coop8_enemies_order (v0.8.1)
--   ehd <id> <damage>     just before an "ehp": what the sender's own player did of it (v0.6.4; an older game doesn't know the word)
--   ekill <id>            it died
--   estab <id> <count>    Angie was stabbed: how far she is, 1-4 (beaten by stabs, never by damage; coop8_enemies_stab_rule)
--   epart <id> <n> [<step> <its health> <health>]   Lady Dimitrescu's last form: how far up the tower the sender is with her
--                         (coop8_enemies_part_side); from the game that runs her also how far she is there (coop8_enemies_part_raise)
--   efinal <id>           Rose's last boss began her finale in the sender's game: she stays there (coop8_enemies_finale_side)
--   edown <1|0>           our player is down / up again: the other game runs the enemies meanwhile
-- Snapshot lines (coop8_ghost.lua's unreliable stream, 15 a second), from the game that runs the enemy:
--   e <id> <x> <y> <z> <qx> <qy> <qz> <qw> <bank> <motion> <frame> <speed> <distance to that game's player>
--     [L<layer>:<bank>:<clip>:<frame>:<blend>:<joint mask>:<blend mode> for each extra layer] [J:<qx>:<qy>:<qz>:<qw>]
--     (its jaw) [D] (it is dead: also sent for DEATH_LINES_S after it died, its death plays on the copy); the nearest
--     first, E_LINES_BUDGET bytes at most
--   ep <id> <offset x y z> <hip x y z> <qx qy qz qw for each EP_JOINTS joint>     (an enemy an event holds: a grab)
-- The following game plays them back on its copy at the moment the friend's body is drawn (coop8_enemies_line_at).
--
-- SAFETY RULE (2026-11-27, three frozen games): never call anything on an enemy the game may have destroyed. The
-- story destroys enemies between two frames (a "KillOperation" on a story step); a call on a destroyed GameObject
-- throws inside the game (System.InvalidOperationException in the log) and the game locked up seconds later. So
-- every frame, before anything else, the list of spawn points is read from the scene again and every enemy we know
-- is checked against it by address (validate); nothing below touches an enemy that was not confirmed this frame.
-- (2026-12-23) Reading that list was half of the mod's cost in a fight, every frame: it is read 10 times a second now, and
-- in between each enemy we know is asked for itself (confirm: its spawn point, the body it holds, that body).
-- Our copies are moved and their held poses put on just before drawing, after the frame's update (where the story
-- destroys enemies): that callback scans again itself, never on the end-of-frame scan, and not while loading.

local GEN = (coop8_enemies_gen or 0) + 1
if coop8_enemies_release_all then pcall(coop8_enemies_release_all) end     -- a reload: puppets get their AI back first
coop8_enemies_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_enemies] " .. tostring(msg)) end end

local POLL_EVERY = 0.1      -- s between health checks of the live enemies
local HP_SEND_EVERY = 0.2   -- s: at most this often per enemy
local APPLY_GUARD = 2.0     -- s: a change we made on the friend's word isn't sent back
local OWN_MARGIN = 1.5      -- m: the friend must be this much nearer before an enemy changes hands
local PUPPET_TIMEOUT = 2.0  -- s without a line from the friend: the puppet gets its AI back
local POS_TAU, ROT_TAU = 0.08, 0.10       -- s: how fast a puppet closes on the newest line (no friend's clock yet)
local SNAP_DIST = 4.0       -- m: further off than this, it is put there at once
-- Handovers (2026-11-29, playtest: control of each lycan flipped every few s between two players at similar
-- distances, and every flip snapped it to the other game's spot - rubberbanding):
--   a following game takes an enemy back only when its player is RELEASE_MARGIN m nearer for RELEASE_HOLD s;
--   for HANDOVER_S s after a game starts following, the enemy glides (HANDOVER_TAU) instead of snapping, unless it
--   is further off than HANDOVER_SNAP.
-- A lycan attacks the player whose game runs it, so who runs it is who it goes for. Since 2026-12-01 (owner's choice:
-- the nearest player, switching sooner, and "a lycan you shoot turns on you for a few seconds, so you can pull one off
-- your friend"): 3 m nearer for 1 s (was 6 m for 1.5 s; a handover glides now), and a hit hands it over (aggro below).
local RELEASE_MARGIN, RELEASE_HOLD = 3.0, 1.0
local HANDOVER_S, HANDOVER_TAU, HANDOVER_SNAP = 0.8, 0.30, 12.0
function coop8_enemies_take_back(d_me, d_friend, nearer_since, now)
    if d_me + RELEASE_MARGIN >= d_friend then return false, nil end
    if not nearer_since then return false, now end
    if now - nearer_since >= RELEASE_HOLD then return true, nil end
    return false, nearer_since
end
-- Aggro (2026-12-01): an enemy our player hurts is run by our game - it turns on our player - and the friend's game
-- follows it ("eaggro <id>"). Each enemy has at most one claim, E.aggro[id] = { mine = bool, t = when }; it holds AGGRO_S,
-- renewed by each hit; while it holds, the game it isn't for never runs the enemy, nearer player or not. A fresh claim of
-- the other player's (under AGGRO_MIN) can't be taken over, so two players shooting one lycan don't flip it on every
-- shot; two claims at once: the host's holds. Pure:
--   coop8_enemies_aggro_active(a, now, mine)   a claim of ours (mine true) / the friend's (false) holding now
--   coop8_enemies_aggro_may_claim(a, now)      may our player's hit claim it
--   coop8_enemies_aggro_accept(a, now, host)   does the friend's claim take it from us
local AGGRO_S, AGGRO_MIN = 6.0, 2.0
function coop8_enemies_aggro_active(a, now, mine)
    return a ~= nil and a.mine == mine and now - a.t < AGGRO_S
end
function coop8_enemies_aggro_may_claim(a, now)
    return not (a and not a.mine and now - a.t < AGGRO_MIN)
end
function coop8_enemies_aggro_accept(a, now, host)
    return not (a and a.mine and now - a.t < AGGRO_MIN and host)
end
-- A player who is down (2026-12-15; before, the lycans stayed on the one lying there, and the friend coming to get them
-- up had a fight nobody's game would hand over): the standing player's game runs the enemies, whoever is nearer and
-- whoever hurt them last. The downed player's game says so itself ("edown 1", "edown 0" once up or dead, and "edown 1" in
-- its re-sync), so a friend's game without this rule never loses its enemies to ours. An enemy holding the downed player
-- in a grab stays with their game until the grab is over. Pure:
--   coop8_enemies_down_rule(we_down, friend_down)   "take": ours, "follow": the friend's, nil: the usual rules
--   coop8_enemies_friend_down(said_t, now)          is the friend's "edown 1" still good (DOWN_GOOD: a lost "edown 0")
local DOWN_GOOD = 100
function coop8_enemies_down_rule(we_down, friend_down)
    if we_down == friend_down then return nil end
    return friend_down and "take" or "follow"
end
function coop8_enemies_friend_down(said_t, now)
    return said_t ~= nil and now - said_t < DOWN_GOOD
end
-- our player's hit: the claim renewed; "eaggro" sent again once the last one sent is a second old (review 2026-12-01:
-- keyed on the claim's own time, renewed by every hit, hits under a second apart sent only the first, and the friend's
-- view of the claim ran out after 6 s while ours went on)
--   coop8_enemies_aggro_claim(a, now) -> the new claim, whether to send "eaggro"
function coop8_enemies_aggro_claim(a, now)
    local sent = a and a.mine and a.sent
    local send = not sent or now - sent >= 1.0
    return { mine = true, t = now, sent = send and now or sent }, send
end
-- Our player attacked just now (coop8_weapons' shot hook calls this; the bots' B.hurt too, standing in for a shot): a
-- lycan's health going down then is our player's doing. The friend's damage, applied here with addManualDamage, lands
-- scaled by the game (bot B 2026-12-01: 31 more than sent), so a drop with no attack of ours isn't taken as ours
-- (it handed lycans over and sent the excess on); it is set back to the friend's value once landed.
local our_attack_t = -100
function coop8_enemies_our_attack(now) our_attack_t = now or os.clock() end
-- Every hit as the game does it (2026-12-23, bots: both players' mechs firing at Heisenberg, only the first one's shells counted: a
-- shot of the gun was the only attack known here, so with the friend's damage landing on the same enemy a hit by our mech, knife,
-- grenade or fist was healed back to the friend's value). app.DamageController.createDamageRecord gets each with its attacker (doDamage is
-- never called as such); the friend's, put on by addManualDamage, comes in the controller's own ManualDamageInfo. Only hits come here, never each frame.
--   coop8_enemies_hit_ours(manual, the attacker's name or nil)     is it our player's doing (another enemy's isn't)
--   coop8_enemies_attacked(e, our last shot, now)                  did our player attack that enemy since the friend's damage began
--                                                                  landing on it (none landing: in the last 0.5 s)
function coop8_enemies_hit_ours(manual, owner)
    local n = not manual and owner ~= nil and tostring(owner)      -- (a player, what they ride, their weapon; a hazard hurts it in both games)
    return n and (n:find("^pl%d") or n:find("^ri%d") or n:find("^wp%d")) ~= nil or false
end
function coop8_enemies_attacked(e, shot_t, now)
    return math.max(shot_t, e.hit_ours_t or -100) >= (e.target and e.target_t - 0.1 or now - 0.5)
end
if not coop8_enemies_damage_hooked then
    coop8_enemies_damage_hooked = true
    sdk.hook(sdk.find_type_definition("app.DamageController"):get_method("createDamageRecord"), function(args)      -- (noted, never skipped)
        local h = coop8_enemies_on_damage
        if not h then return end
        local ok, err = pcall(h, args)
        if not ok and log and (not coop8_err_new or coop8_err_new("enemy hits", err)) then log.info("[coop8_enemies] a hit wasn't looked at: " .. tostring(err)) end
    end, function(r) return r end)
end
-- Nothing put on an enemy is worked in while the bag or the pause menu is open: what waits for it waits on. Pure but for e.
function coop8_enemies_hold_times(e, d)
    for _, k in ipairs({ "kill_t", "put_t", "target_t", "hit_ours_t", "friend_kill_t" }) do if e[k] then e[k] = e[k] + d end end
end
coop8_enemies_on_damage = function(args)
    if coop8_enemies_gen ~= GEN then return end
    local at = sdk.to_int64(args[2])
    for _, e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do      -- (E is made further down)
        if e.dc and e.dc:get_address() == at then
            local info = sdk.to_managed_object(args[3])
            local man = e.dc:get_field("ManualDamageInfo")
            local ow = info:call("get_AttackOwner")
            if coop8_enemies_hit_ours(man ~= nil and man:get_address() == info:get_address(), ow and ow:call("get_Name")) then e.hit_ours_t = os.clock() end
            return
        end
    end
end
-- Stuck copies (2026-12-01, bot B in the barn fight; owner 2026-11-30: "the lychan grab animations are not syncs
-- between games"): a lycan that jumped off a roof in the friend's game stayed on the roof in ours, 7-10 m from its
-- lines for minutes, so the one grabbing the friend wasn't there. Our transform moves are taken by app.MoveController
-- as a move of the character controller, which the roof stopped (DesireDeltaPosition (0.80 -4.82 5.24),
-- ActualDeltaPosition 0); its own MoveController.warp puts it there at once (the copies were on their lines a moment
-- later and followed after). So a copy more than snap m off (SNAP_DIST; HANDOVER_SNAP while it glides after a
-- handover), or more than UNSTICK_DIST off for UNSTICK_S, is warped - at most every WARP_EVERY s. Pure.
local UNSTICK_DIST, UNSTICK_S, WARP_EVERY = 1.5, 0.4, 0.5
function coop8_enemies_unstick(d, off_since, last_warp, now, snap, gliding)
    if last_warp and now - last_warp < WARP_EVERY then return false, off_since end
    if d > snap then return true, nil end
    if gliding or d <= UNSTICK_DIST then return false, nil end
    if not off_since then return false, now end
    if now - off_since >= UNSTICK_S then return true, nil end
    return false, off_since
end
-- Played back, not chased (2026-12-01; owner, watching bot B: "the lycans seem to have a little bit of
-- rubberbanding"). A copy that closed on the newest line (POS_TAU) sped up as each line came in, 15 a second, and
-- slowed until the next (0.2 to 2.5 times the real one's speed, frame to frame); and its clip's own root motion moved
-- it on while we pulled it back to the line. Now each line is kept with its time on the friend's clock, and the copy is
-- put where the lines say the enemy was at the moment the friend's body is drawn (coop8_ghost_render_time, DELAY
-- behind): its place and turn blended between the two lines around that moment, its clip and layers those of the
-- line at or before it, so a lycan and the friend it goes for move together, and its legs with its body. Its own
-- clip doesn't move it while it is a copy (MoveController.RootPositionScale / RootRotationScale 0, given back as they
-- were). Past the newest line (a late packet) it goes on at its last speed for EXTRAP s at most, then waits; not
-- after a jump faster than EXTRAP_MAX_V (a warp in the friend's game). Pure:
--   coop8_enemies_line_push(buf, t, v, f, xl)  { t, v = { x y z qx qy qz qw }, f = the line's numbers, xl = its
--                                               extra layers } kept newest last, LINE_KEEP at most; an older time is
--                                               dropped (false), one more than 1 s back starts the list over
--   coop8_enemies_line_at(buf, rt)             v at rt, and the newest line at or before rt (the first if none is)
-- (LINE_KEEP 20, 1.3 s at the friend's 15 lines a second: the drawn moment is DELAY behind the newest, and up to 0.8 s
-- more after a stall here the game makes up - coop8_draw_clock_step; 8 held a copy still there, v0.5.8)
local LINE_KEEP, EXTRAP, EXTRAP_MAX_V = 20, 0.1, 12.0
function coop8_enemies_line_push(buf, t, v, f, xl)
    local last = buf[#buf]
    if last and t <= last.t then
        if t >= last.t - 1 then return false end
        for i = #buf, 1, -1 do buf[i] = nil end
    end
    buf[#buf + 1] = { t = t, v = v, f = f, xl = xl }
    while #buf > LINE_KEEP do table.remove(buf, 1) end
    return true
end
function coop8_enemies_line_at(buf, rt)
    local n = #buf
    if n == 0 then return nil, nil end
    local cur = buf[1]
    for i = n, 1, -1 do
        if buf[i].t <= rt then cur = buf[i] break end
    end
    local last, prev = buf[n], buf[n - 1]
    if rt > last.t then
        local span = prev and last.t - prev.t or 0
        if span > 1e-3 then
            local dx, dy, dz = last.v[1] - prev.v[1], last.v[2] - prev.v[2], last.v[3] - prev.v[3]
            if math.sqrt(dx * dx + dy * dy + dz * dz) / span <= EXTRAP_MAX_V then
                local k = math.min(rt - last.t, EXTRAP) / span
                local lv = last.v
                local out = { lv[1] + dx * k, lv[2] + dy * k, lv[3] + dz * k }
                for i = 4, #lv do out[i] = lv[i] end                  -- (its turn, its jaw)
                return out, cur
            end
        end
        return last.v, cur
    end
    if n == 1 or rt <= buf[1].t then return buf[1].v, cur end
    return (coop8_pose_at and coop8_pose_at(buf, rt, 3)) or last.v, cur
end
-- The jaw goes with each line (2026-12-01; owner: "sometimes their jaw gets stretched back"): a lycan's jaw isn't its
-- clips' alone - bot B, the same clip on both, a copy's jaw 17 degrees off the real one's for 15 s - so the runner adds
-- the jaw joint's local turn as " J:x:y:z:w" (after the layers; older versions read only the first 12 numbers), it is
-- blended between the lines with the rest (v[8..11]; 0 0 0 0 when a line has none) and put on the copy just before
-- drawing, as a held enemy's pose is. Pure:
--   coop8_enemies_jaw_token(q) -> " J:x:y:z:w";  coop8_enemies_jaw_parse(word) -> { x, y, z, w } or nil
function coop8_enemies_jaw_token(q)
    return string.format(" J:%.3f:%.3f:%.3f:%.3f", q.x, q.y, q.z, q.w)
end
function coop8_enemies_jaw_parse(w)
    local x, y, z, ww = w:match("^J:(-?[%d%.]+):(-?[%d%.]+):(-?[%d%.]+):(-?[%d%.]+)$")
    if not x then return nil end
    return { tonumber(x), tonumber(y), tonumber(z), tonumber(ww) }
end
-- Enemies waiting in the pool sit at y = -100. Only there: an arena can lie far below it (Rose's Executioner, -179: taken for the pool,
-- he was never sent nor followed, and each game ran its own, 2026-12-24). Pure.
function coop8_enemies_pool(y) return y <= -90 and y >= -110 end

local prev_E = coop8_enemies
coop8_enemies = { tracked = {}, puppets = {}, pending_kill = {}, aggro = {}, sent = 0, applied = 0,
    move = { sent = 0, recv = 0, taken = 0, released = 0 } }
local E = coop8_enemies
-- What the other scripts keep of a world, dropped with it (review 2026-12-21): coop8_world_forget[name] = function(whose),
-- "mine" for what they remember of our own world, "theirs" for the friend's changes waiting here. Called below.
coop8_world_forget = coop8_world_forget or {}
-- coop8_world_gone_listeners[name] = function(kind): our world goes now, by a Restart too ("retry": what stays done is kept then, but what goes
-- both ways or is counted starts afresh). At the scene change, and once more a little later.
coop8_world_gone_listeners = coop8_world_gone_listeners or {}
local function world_gone(kind)
    for name, f in pairs(coop8_world_gone_listeners) do
        local ok, err = pcall(f, kind)
        if not ok and log then pcall(log.info, "[coop8_enemies] world gone " .. tostring(name) .. ": " .. tostring(err)) end
    end
end
local function forget_world(whose)
    for name, f in pairs(coop8_world_forget) do
        local ok, err = pcall(f, whose)
        if not ok and log then pcall(log.info, "[coop8_enemies] forget " .. tostring(name) .. ": " .. tostring(err)) end
    end
end
-- (the friend's tie-break rank kept over a reload of this script: the friend sends it once - review 2026-12-01: after a
-- reload both games could think themselves the host, and turn down each other's claims)
E.friend_rank = prev_E and prev_E.friend_rank

-- Never run from the friend's game (2026-11-30, the owner's castle save: bot A's game took its Duke over from B's, his
-- AI off and moved by the other game): the Duke (em4070: him and his carriage). His shop is each player's own, so his
-- AI and his talk belong to the game whose player stands at his counter. He still comes out in both games (espawn).
-- (playtest 2026-12-19) And Lady D while she walks the castle (em1000: no health, the story's own script moves her):
-- driven from the friend's game she stood idle in the cellar after the story had walked her own copy out of it.
-- Each game's Lady D walks by its own script. Her last form (em1230) and the daughters are fought, so they stay shared.
local OWN_ONLY = { "/em4070_", "/em1000_" }
local function puppetable(id)
    for _, p in ipairs(OWN_ONLY) do if id:find(p, 1, true) then return false end end
    return true
end
coop8_enemies_puppetable = puppetable         -- (for the tests)

-- Host for ties (2026-11-27, owner: "one glitched through the wall and was able to hit the second bot through the
-- wall"). An enemy is run by the game whose player is nearer by OWN_MARGIN; with the two players side by side
-- neither was, so BOTH games ran the enemy with its own AI, the two copies drifted apart, and when one game took it
-- over later its copy jumped across the gap, through walls. Now a tie goes to the host: each game draws a number
-- once (kept over script reloads), they swap it ("erank"), the lower one is the host. A tie never leaves an
-- enemy run in both games.
if not coop8_enemy_rank then
    math.randomseed(os.time() + math.floor((os.clock() % 1000) * 1000000))
    coop8_enemy_rank = math.random(1, 1073741823)
end
local function is_host()
    -- the session's host (coop8_join.lua) leads ties too, so one game leads both the objectives and the enemies
    local role = coop8_join_role and coop8_join_role()
    if role == "host" then return true elseif role == "guest" or role == "joiner" then return false end
    if not E.friend_rank then return true end
    if E.friend_rank == coop8_enemy_rank then return false end     -- (equal: both wait for a redraw; never both host)
    return coop8_enemy_rank < E.friend_rank
end
coop8_enemies_is_host = is_host

-- Parties of up to 4 (2026-12-22, docs/superpowers/specs/2026-12-22-four-players-design.md) ----------------------
-- With one friend the two games settle between them who runs an enemy (nearer, hurt it last, not down). With more they
-- can't: each knows only its own distance for sure. So the session's host says it for each enemy, to everybody:
--   eown <id> <who>     who: "host", or the runner's id (as in "@P": coop8_my_id / coop8_slot_ids)
-- The others follow that game's lines and nobody else's. A hit ("eaggro") is a request to the host then. A runner the
-- host hears no lines from (it is loading, in a scene, hasn't got the enemy out) is passed over for LACK_S; a follower that
-- gets no lines gives its copy its AI back after PUPPET_TIMEOUT, as ever, so an enemy never stands there for good.
-- Pure: coop8_enemies_assign(r, ps, now) -> true when the runner changed
--   r = { cur = slot (0: the host itself), t = since, claim = { who, t }, lacks = { [slot] = when } }
--   ps[slot] = { d = distance, down =, held = holds somebody in a grab, heard = its last line }, only those who are here
E.own, E.asg, E.heard = prev_E and prev_E.own or {}, prev_E and prev_E.asg or {}, prev_E and prev_E.heard or {}
E.LACK_S, E.SILENT_S = 10.0, 2.5
if coop8_slot_fields then coop8_slot_fields("enemies", E, { "friend_down_t" }, function() return {} end) end
if coop8_ev_words then
    coop8_ev_words(coop8_ev_any, "espawn edone ekill ehp ehd ehn edown estab efinal epart eworld")
    coop8_ev_words(coop8_ev_host, "eaggro ebody")
end
local function many() return coop8_many_friends ~= nil and coop8_many_friends() end
function coop8_enemies_assign(r, ps, now)
    r.lacks = r.lacks or {}
    local cp = r.cur and ps[r.cur]
    if r.cur and r.cur ~= 0 and cp and now - math.max(r.t or 0, cp.heard or 0) > E.SILENT_S then r.lacks[r.cur] = r.lacks[r.cur] or now end
    for k, at in pairs(r.lacks) do
        if now - at > E.LACK_S or (ps[k] and (ps[k].heard or 0) > at) then r.lacks[k] = nil end
    end
    local function fit(k) return ps[k] ~= nil and not ps[k].down and not r.lacks[k] end
    local want = nil
    if r.claim and now - r.claim.t < AGGRO_S and fit(r.claim.who) then want = r.claim.who r.near_t = nil
    else
        local best = nil
        for k = 0, 3 do if fit(k) and (not best or ps[k].d < ps[best].d) then best = k end end
        want = best
        if best and r.cur and r.cur ~= best and fit(r.cur) then
            if ps[best].d + RELEASE_MARGIN >= ps[r.cur].d then want, r.near_t = r.cur, nil
            else
                r.near_t = r.near_t or now
                if now - r.near_t < RELEASE_HOLD then want = r.cur end
            end
        else r.near_t = nil end
    end
    if cp and cp.held and not r.lacks[r.cur] then want = r.cur end           -- (a grab plays out where it began)
    if r.pin and ps[r.pin] and not r.lacks[r.pin] then want = r.pin end      -- (its finale: see coop8_enemies_finale_side)
    if want == nil or want == r.cur then return false end
    r.cur, r.t, r.near_t = want, now, nil
    return true
end
-- May who runs it change now? A boss whose fight is a script of its own (Heisenberg: e.staged) seldom does: every change cut into a move, a
-- grab or an order of his, and he stood still for good one way or another (bots 2026-12-23, 6 of 9 fights). At most every SIDES_S s,
-- never near his turning point nor after it. A runner who is down or gone still loses him. Any other boss: at most every 10 s (two
-- players shooting Miranda moved her over every 2 s, and each time her attack was cut off; bots 2026-12-23). Pure.
function coop8_enemies_may_change(staged, hp, stop, since, boss)
    if not staged then return not boss or since >= 10.0 end
    return hp ~= nil and stop ~= nil and hp > stop + 9000 and since >= 20.0
end
-- the host: player k (0: ours) hurt it. A fresh claim of another's stands AGGRO_MIN.
function E.claim(id, k, now)
    local r = E.asg[id] or {}
    E.asg[id] = r
    if r.claim and r.claim.who ~= k and now - r.claim.t < AGGRO_MIN then return false end
    r.claim = { who = k, t = now }
    E.asg_t = 0                                    -- (looked at on the next frame)
    return true
end
-- who runs it, as a slot of ours (0: this game; nil: nobody said)
function E.runner(id)
    if is_host() then return E.asg[id] and E.asg[id].cur end
    local who = E.own[id]
    if who == nil then return nil end
    if who == "host" then return 1 end
    if who == coop8_my_id then return 0 end
    for k = 2, 3 do if coop8_slot_ids[k] == who then return k end end
    return nil
end
-- A line about it from friend `slot`: is it theirs to say? And a copy that goes over to another friend's lines starts on
-- them afresh (another clock), gliding from where it is.
function E.line_turn(id, pp, slot, now)
    if many() then
        local run = E.runner(id)
        if run ~= nil then if run ~= slot then return false end
        elseif not (pp and (pp.from or 1) == slot) then return false end
    end
    if pp and (pp.from or 1) ~= slot then
        pp.from, pp.lines, pp.ep_buf, pp.off, pp.taken, pp.nearer_since = slot, nil, nil, nil, now, nil
        log("follows friend " .. slot .. "'s now: " .. id)
    end
    return true
end
-- the host's note of who sends lines about what (before anything else looks at them: also while a scene runs here)
function E.hear(lines, slot, now)
    for _, line in ipairs(lines) do
        local id, x, y, z = line:match("^e (%S+) (%S+) (%S+) (%S+) ")
        if id then
            local h = E.heard[id] or {}
            E.heard[id] = h
            h[slot] = { t = now, x = tonumber(x) or 0, y = tonumber(y) or 0, z = tonumber(z) or 0, dead = line:find(" D$") ~= nil }
        else
            id = line:match("^epc? (%S+) ")
            local h = id and E.heard[id] and E.heard[id][slot]
            if h then h.held = true end
        end
    end
end
function E.own_word(id)
    local r = E.asg[id]
    local who = r and r.cur and (r.cur == 0 and "host" or coop8_slot_ids[r.cur])
    return who and "eown " .. id .. " " .. who or nil
end
if coop8_slot_drops then
    coop8_slot_drops.enemies = function(k)
        for _, r in pairs(E.asg) do
            if r.cur == k then r.cur = nil end
            if r.claim and r.claim.who == k then r.claim = nil end
            if r.lacks then r.lacks[k] = nil end
        end
        for _, h in pairs(E.heard) do h[k] = nil end
        E.asg_t = 0
    end
end

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end
local function player()
    local p = sdk.get_managed_singleton("app.PropsManager")
    return p and safe(p.get_field, p, "<Player>k__BackingField")
end
local function addr(o) return o and safe(o.get_address, o) or nil end
local function pos_of(go) return safe(function() return go:call("get_Transform"):call("get_Position") end) end
local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

local function id_of(info)
    local go = safe(info.call, info, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    local f = go and safe(go.call, go, "get_Folder")
    local fname = f and safe(f.call, f, "get_Name")
    if not name then return nil end
    return (tostring(fname or "?") .. "/" .. tostring(name)):gsub("%s", "_")
end

-- Validation --------------------------------------------------------------------------------------------------
local info_ids = {}         -- spawn point address -> id (ids are read once per spawn point, re-read every 5 s)
local info_base = {}        -- spawn point address -> its name, before numbering
-- Several spawn points of one name in one folder, in the level's order, which is the same in both games (bots 2026-12-22): "X" the
-- first, "X#2" the LAST, "X#3", "X#4"... those between. (Up to v0.5.19 all but the first became "X#2" and only the last of them was
-- known to the mod: a friend on that version means that one by it.) keys: their addresses in order; base: [address] = name. Pure.
function coop8_enemies_names(keys, base)
    local count, at, ids = {}, {}, {}
    for _, a in ipairs(keys) do local b = base[a] if b then count[b] = (count[b] or 0) + 1 end end
    for _, a in ipairs(keys) do
        local b = base[a]
        if b then
            local k = (at[b] or 0) + 1
            at[b] = k
            ids[a] = k == 1 and b or b .. "#" .. (k == count[b] and 2 or k + 1)
        end
    end
    return ids
end
local ids_t = -100
local valid_t = -1          -- os.clock() of the last validation; E.ok is false when the scene couldn't be read
-- The pre-draw scan (see PrepareRendering below) holds for the rest of that frame (P_REUSE s at most): the end-of-frame
-- jobs, snapshot provider and handlers come after the draw and before the next frame's update (review 2026-12-01: each
-- scanned again, 0.45 ms in the village, about 40 times a second more than before). A scan made anywhere else holds
-- 2 ms, as before. The pre-draw callback forgets its scan at the start of every frame.
local P_REUSE = 0.006
local p_scan_t = -2
local full_t = -100         -- os.clock() of the last scan that could read the scene (see confirm)
E.ok = false
local kill_here

local give_root_back
local release                  -- (assigned in the movement section: poll hands a copy back when our player hurts it)
-- A pooled lycan's body comes out again as another enemy. Dropped while a copy (it died as one), its AI was left switched
-- off, so the next enemy in it never took in its own coming out, and no hit in this game did anything to it (bots 2026-12-16;
-- in every version before). Nothing is called on a body that is gone: its AI goes back on once the body is confirmed
-- as an enemy again (which isn't followed for PUPPET_SETTLE s: it comes out as it does in the game).
E.left_off = {}          -- [address of the body] = when
local function wake_body(e)
    if not E.left_off[e.addr] then return end
    E.left_off[e.addr] = nil
    local th = safe(e.up.call, e.up, "get_think")
    if th then pcall(th.call, th, "requestThinkOn(System.Object)", e.up) end
    log("its body was a copy's before: its AI back on: " .. e.id)
end
local function drop(id, why)
    local pp = E.puppets[id]
    if pp then
        E.puppets[id] = nil
        E.move.released = E.move.released + 1                  -- its objects are gone: nothing to hand back but
        if give_root_back then give_root_back(pp) end            -- its MoveController's root scales (pooled lycans)
        if pp.e then E.left_off[pp.e.addr] = os.clock() end      -- (its AI: when that body comes out again, see wake_body)
    end
    E.tracked[id] = nil
    E.aggro[id] = nil
end

local not_ready = {}        -- enemy address -> when we last found it not set up
local function validate(now)
    -- (the reuse windows go by os.clock, whatever clock the caller passes: the ghost's end-of-frame jobs pass its frame
    -- clock, this frame's START, and against a scan stamped by os.clock late in the last frame it read "this frame" -
    -- what the update since had removed was touched again; review 2026-12-02, t_enemy_scan_frames)
    local wall = os.clock()
    if wall - valid_t < 0.002 then return E.ok end     -- already done this frame
    if valid_t == p_scan_t and wall - valid_t < P_REUSE then return E.ok end    -- this frame's pre-draw scan
    E.scans = (E.scans or 0) + 1
    valid_t = wall
    E.ok = false
    local list = find_all("app.Spawn.EnemySpawnInfo")
    if not list then return false end                  -- unreadable this frame: touch nothing
    local refresh = now - ids_t > 5
    if refresh then ids_t = now info_base = {} not_ready = {} end
    local live, keys, points, news = {}, {}, {}, false
    for _, info in ipairs(list) do
        local a = addr(info)
        if a then
            keys[#keys + 1], points[#points + 1] = a, info
            if not info_base[a] then
                local b = id_of(info)
                if b then info_base[a], news = b, true end
            end
        end
    end
    -- (a point of a loaded area: all numbered again from those that are here now, review 2026-12-22: an area that went and came
    -- back within 5 s kept its old numbers taken, and its first enemy was "#2" till the next refresh)
    if news then info_ids = coop8_enemies_names(keys, info_base) end
    for i, a in ipairs(keys) do
        local id = info_ids[a]
        if id then
            local inst = safe(points[i].call, points[i], "get_spawnInstance")
            live[id] = { info = points[i], inst = inst, inst_addr = addr(inst) }
        end
    end
    for id, e in pairs(E.tracked) do
        local l = live[id]
        if not l or not l.inst or l.inst_addr ~= e.addr then drop(id, "gone") end
    end
    for id, l in pairs(live) do
        if l.inst and not E.tracked[id] and now - (not_ready[l.inst_addr] or -100) > 1.0 then
            -- An enemy that isn't set up yet (title screen, loading) throws on get_damageController (1674 game
            -- exceptions in one start, 2026-11-27): ask get_hasReferences first, and look again a second later.
            local up = safe(l.inst.call, l.inst, "getComponent(System.Type)", sdk.typeof("app.EnemyUpdater"))
            local ready = up and safe(up.call, up, "get_hasReferences") == true
            local dc = ready and safe(up.call, up, "get_damageController")
            if not dc then not_ready[l.inst_addr] = now end
            if dc then
                local e = { id = id, info = l.info, go = l.inst, addr = l.inst_addr, up = up, dc = dc, hp = safe(dc.call, dc, "get_health"),
                    dead = safe(dc.call, dc, "get_isDead") == true, sent_t = 0, t0 = os.clock() }
                E.tracked[id] = e
                wake_body(e)
                if E.pending_kill[id] and not e.dead then
                    E.pending_kill[id] = nil
                    E.ok = true
                    kill_here(e, "the friend killed it before it appeared here")
                end
            end
        elseif l.inst and E.tracked[id] then
            E.tracked[id].go, E.tracked[id].info = l.inst, l.info      -- fresh handles to the same objects
        end
    end
    E.live = live          -- this frame's spawn points: id -> { info, inst }
    E.ok, full_t = true, wall
    return true
end
-- The enemies we know, confirmed without reading the scene's list (2.2 ms a frame in a fight, now ~0.1): for what touches
-- E.tracked alone. Whatever touches a spawn point (E.live) or waits for a new enemy still calls validate. An enemy is there
-- when its spawn point is (get_Valid answers for a destroyed object too, nothing else is asked of one), holds the body we
-- know, and that body is there. New ones are found by the scan, SCAN_EVERY s apart as the health look always was.
-- again: not on a check made earlier in this frame (the pre-draw one: the update ran since)
local SCAN_EVERY = 0.1
local conf_t, p_conf_t = -1, -2
local function still_there(e)
    if not coop8_alive(e.info) then return false end
    local inst = safe(e.info.call, e.info, "get_spawnInstance")
    return inst ~= nil and inst ~= false and addr(inst) == e.addr and coop8_alive(inst)
end
local function confirm(now, again)
    local wall = os.clock()
    if not again then
        if wall - valid_t < 0.002 or (valid_t == p_scan_t and wall - valid_t < P_REUSE) then return E.ok end
        if wall - conf_t < 0.002 or (conf_t == p_conf_t and wall - conf_t < P_REUSE) then return true end
    end
    if not E.ok or not coop8_alive or wall - full_t >= SCAN_EVERY or wall < full_t then return validate(now) end
    for id, e in pairs(E.tracked) do
        if not still_there(e) then drop(id, "gone") end
    end
    conf_t = wall
    return true
end
E.confirm = confirm        -- (dev test t_enemy_confirm)
-- a new frame, before anything can end it early: what was confirmed in the last one isn't in this one; and: confirmed for this one
function E.frame_new() p_scan_t, p_conf_t = -2, -2 end
function E.frame_held() p_scan_t, p_conf_t = valid_t, conf_t end
E.validate = validate      -- (dev test t_enemy_scan_frames)

-- Who is out (2026-11-27) -------------------------------------------------------------------------------------
-- Enemies, animals and villagers are brought out by small story trees, many of them on a trigger zone that only
-- the player who walked there fires. In Luiza's house the villagers were out in one bot's game and never in the
-- other's, so the friend's cutscenes had people and props missing (owner's report; bots: em4103 / em4104 / em4105
-- "awake" in A only). When a spawn point brings its enemy out in one game, the other game asks its own spawn point
-- for the same, with the game's own call: SpawnInfo.requestSpawn(SpawnStateName.Spawn, nil) (traced: the game
-- itself passes a state value and no requester).
--   espawn <id>
E.spawned = E.spawned or {}
E.pending_spawn = E.pending_spawn or {}
E.spawn_applying = E.spawn_applying or {}
E.spawn_retry = E.spawn_retry or {}
-- (2026-11-28) Why a request is refused: enemies come from a fixed pool per kind (app.SpawnInstancePool, e.g.
-- "em1240Pool" = 8 lycans). An enemy the story ends while it is still awake is only put back in the pool once the
-- player is far away (bot B: 4 barn lycans finished by the story kept 4 of the 8 slots, hidden but updating, until
-- B's player was moved 90 m off; then all 4 went back). Until then the next wave's requests are refused
-- (get_isLatestRequestFaild). So the request is repeated every 4 s for 2 minutes, and given up once the friend's
-- game has finished that enemy.
-- (2026-12-22) Some places also let only so many be out at once (Rose's castle: 4 mold creatures, with free bodies in the
-- pool), so an enemy the friend is still fighting could be refused for longer than that, and never appeared here. While the
-- friend's game still sends its lines (E.unseen[id] = the last one) it is asked for on, every 10 s; one given
-- up (E.gave_up) is asked for again once a line for it comes. Pure:
-- Never while the spawn point is still bringing it out (busy: some have a delay of their own, em1600 3.5 s): asked again
-- then, the game throws it back to waiting for a body, the only one of its kind maybe in its hands already.
--   coop8_enemies_retry_rule(n, since, seen_ago, busy) -> "wait" / "ask" / "stop"
--   coop8_enemies_spawn_busy(state, left) -> is a spawn point in this state (its CurrentStateHash), left s of its own delay
--   to go (E.delay_left; it runs in the state "Spawn", the one of waiting for a body too), bringing one out
E.unseen = E.unseen or {}
E.gave_up = E.gave_up or {}
local SPAWN_RETRY_GAP, SPAWN_RETRIES = 4, 30
function E.delay_left(info)
    local t = safe(info.get_field, info, "SpawnWaitTimer")
    if not t or safe(t.get_field, t, "<isSet>k__BackingField") ~= true or safe(t.get_field, t, "<isOver>k__BackingField") == true then return 0 end
    return safe(t.get_field, t, "<timerSec>k__BackingField") or 0
end
function coop8_enemies_spawn_busy(state, left)
    if left and left > 0 then return true end
    if not E.busy_states then
        E.busy_states = {}
        local td = sdk.find_type_definition("app.Spawn.SpawnStateName")
        for _, n in ipairs({ "SpawnWaitHash", "SpawnSetupHash", "FinishWaitHash" }) do
            local f = td and td:get_field(n)
            local v = f and safe(f.get_data, f, nil)
            if v then E.busy_states[v] = true end
        end
    end
    return E.busy_states[state] == true
end
-- (one whose lines came and stopped is gone in the friend's game too: the castle's em1600 is there for a moment and taken away by
-- the story, and would have come out in ours alone, with its 9999 health, once there was room; bots 2026-12-22)
local SEEN_GONE = 15
function coop8_enemies_retry_rule(n, since, seen_ago, busy)
    if seen_ago and seen_ago > SEEN_GONE then return "stop" end
    if busy and since <= 30 then return "wait" end
    if n < SPAWN_RETRIES then return since > SPAWN_RETRY_GAP and "ask" or "wait" end
    if not seen_ago or seen_ago > 5 then return "stop" end
    return since > 10 and "ask" or "wait"
end
-- (2026-12-22) Put away here: the game puts a place's enemies away when our player leaves it; their points go on saying "out", without
-- a body. In the friend's game, where somebody stayed, they are still there, and when we came back to the friend's side nothing
-- brought ours out again (bots, Rose's chapter 10_1: four mold creatures around the friend, none in our game, for good). While
-- the friend's lines for one come and theirs is near us, its point is asked again: it comes out, and follows theirs. Pure:
--   coop8_enemies_back_rule(st)   st = { away = s it has been put away with their lines coming, d = m from theirs to our player,
--   asked = s since we last asked (nil: never) }
E.put_back = E.put_back or {}
E.unseen_at = E.unseen_at or {}          -- [id] = { x, y, z }: where the friend's is (with E.unseen)
local BACK_NEAR, BACK_AFTER, BACK_GAP = 35.0, 2.0, 5.0
function coop8_enemies_back_rule(st)
    if st.d == nil or st.d > BACK_NEAR or st.away < BACK_AFTER then return false end
    return st.asked == nil or st.asked > BACK_GAP
end
E.presence = E.presence or { sent = 0, applied = 0 }
local SPAWN_STATE = nil
local function spawn_state()
    if SPAWN_STATE == nil then
        local td = sdk.find_type_definition("app.Spawn.SpawnStateName")
        local f = td and td:get_field("Spawn")
        SPAWN_STATE = f and safe(f.get_data, f, nil) or false
    end
    return SPAWN_STATE
end
-- (playtest 2026-12-05) The friend's two crashes in the barn (2026-11-30, 2026-12-05) both came 0.3-0.45 s after the
-- barn's rallying lycan (c02_1_Barn_01/em1240_SpawnInfo_I_Eat, entrance "Inspire") came out in the friend's game on
-- the owner's word, after several requests had waited for a pool slot. Later that day the friend's game brought the
-- same lycan out itself and didn't crash. Only that point and the court's em1240_Court_E_04 have this entrance, so a
-- spawn point whose entrance is "Inspire" is never brought out on the friend's word: each game's own story does it.
local NO_FORCE = { Inspire = true }
-- (playtest 2026-12-19) Bosses and story characters are never brought out on the friend's word either: each game's
-- own story brings them out with their script. Brought out that way they had none: the Duke was asked 30 times in the
-- owner's game and stayed invisible (in the world and in his own cutscene) for the rest of the session; Lady D stood
-- idle in the cellar, and the friend's game copied her after its own had left by the story; a daughter came out early
-- and was missing from the scene that brings her out. Their model numbers (boss_survey.txt, the chapter catalogs):
-- em1000 / em1001 Lady D, em1230 her last form, em1260-em1262 the daughters, em1060 / em1061 Urias, em1300-em1302
-- Moreau, em1310 Heisenberg, em1320 Miranda, em1330 / em1360 the cult's figures, em1370 Angie, em1380 the baby, and
-- every em4xxx (the Duke, the villagers). Also anything in a merchant's, NPCs' or boss's folder.
local STORY_MODELS = { em1000 = true, em1001 = true, em1230 = true, em1260 = true, em1261 = true, em1262 = true,
    em1060 = true, em1061 = true, em1300 = true, em1301 = true, em1302 = true, em1310 = true, em1320 = true,
    em1330 = true, em1360 = true, em1370 = true, em1380 = true }
function coop8_enemies_story_char(id)
    if type(id) ~= "string" then return false end
    local folder, name = id:match("^(.-)/([^/]+)$")
    folder, name = folder or "", name or id
    local em = name:match("^(em%d%d%d%d)")
    if em and (STORY_MODELS[em] or em:sub(1, 3) == "em4") then return true end
    return folder:find("Merchant", 1, true) ~= nil or folder:find("NpcSet", 1, true) ~= nil
        or folder:find("Boss", 1, true) ~= nil
end
-- (playtest 2026-12-19) Nor a cutscene's own actors ("..._EV_<n>", coop8_enemies_scene_actor): the hand-bite lycan,
-- brought out in the friend's game when the owner's scene brought out its own, then stood invisible in the owner's
-- scene. Each game's scene brings its actors out itself.
function coop8_enemies_force_ok(appear, id)
    if NO_FORCE[appear or ""] then return false end
    if coop8_enemies_scene_actor and coop8_enemies_scene_actor(id) then return false end
    return not coop8_enemies_story_char(id)
end
E.appear = E.appear or {}
E.no_force = E.no_force or {}
local function appear_of(info)
    local ol = safe(function() return info:get_field("Options"):get_field("OptionList") end)
    local o = ol and (safe(ol.call, ol, "get_Count") or 0) > 0 and safe(ol.call, ol, "get_Item", 0) or nil
    local s = o and safe(o.get_field, o, "AppearSet")
    local n = s and safe(s.get_field, s, "Name")
    return n and tostring(n) or ""
end
E.appear_of = appear_of    -- (dev test t_crash_guards)
-- Bringing an enemy out on the friend's word: only in a settled game, and never two within SPAWN_GAP s (coop8_story.lua's
-- coop8_settled: bot B crashed 2.5 s after 10 came out in one frame while a chapter loaded). Every way to spawn_here goes by
-- it (audit 2026-12-18: the waiting spawns did; the asking-again - every 4 s, all of a burst at the same moment, settled or
-- not, a Restart's loading included - and an "espawn" arriving in a settled game, many at once after a re-sync, didn't).
local SPAWN_GAP = 0.2
function coop8_enemies_spawn_now(settled, last, now)
    return settled == true and (last == nil or now - last >= SPAWN_GAP or now < last)
end
-- A kind with one body in its pool (2026-12-22, bots, Rose's doll em1800): its story walks it from spawn point to spawn point,
-- suspended at one - never killed, never finished; the point still says "spawned", without a body - and out at the next. In the
-- friend's game it kept standing at the old one, and the next waited for its body for good. So on the friend's word for the next
-- one ours is put back first, and a suspended point isn't "out": it can be the next one again. Pure:
--   coop8_enemies_body_rule(age, host, left, held) -> "take" / "keep" / "wait"
--     age: s since our own story brought ours out (nil: it didn't); left: the friend's spot is one our own story has moved on from;
--     held: ours holds our player (put back in a grab, it would leave the player in it).
--   Where the host's is counts (review 2026-12-22): both stories moved it at the same moment, or a guest's story runs behind (into the
--   room later, a Restart) - the host keeps its own and says where, and the guest follows.
--   coop8_enemies_word_rule(one, many, host, from_host)   3-4 players: a guest hears only the host about such a kind, or it would
--     stay with whichever word came last. The host says a guest's spot again once it has taken it
--     (with two players too: a guest's story moved her on just as the host's word came, and each had her where the other had been).
function coop8_enemies_body_rule(age, host, left, held)
    if host and (left == true or age ~= nil and age < 1.5) then return "keep" end
    return held and "wait" or "take"
end
function coop8_enemies_word_rule(one, many_, host, from_host)
    return not (one and many_ and not host) or from_host == true
end
--   coop8_enemies_body_ask(host, one, out)    a guest's re-sync ("ebody <spot>"): the host, with none of it out, takes that spot
--   coop8_enemies_body_relay(one, many, host, live)   3-4 players, the host elsewhere (no such point there): it passes a guest's word on
-- Only for the kinds that walk (second review 2026-12-22): others with one body (em1600 in Rose's castle) have a fight of their own at
-- each point, and a live one would be taken out of it.
E.WALKS = { em1800 = true }
function E.one_body(id) return E.WALKS[E.model_of(id) or ""] == true and (E.bodies_of(id) or 1) == 1 end
function coop8_enemies_body_ask(host, one, out) return host == true and one == true and not out end
function coop8_enemies_body_relay(one, many_, host, live) return one == true and many_ == true and host == true and not live end
E.came_t = E.came_t or {}
E.pools = { t = -100 }
function E.model_of(id) return id:match("([^/]+)$"):match("^(em%d%d%d%d)") end
function E.bodies_of(id)                            -- how many bodies its kind has here (nil: no pool of its own)
    local now = os.clock()
    if now - E.pools.t > 10 or now < E.pools.t then
        local all = find_all("app.SpawnInstancePool")
        if not all then E.pools.t = now return E.pools[E.model_of(id) or ""] end      -- (not to be had just now: the last count)
        E.pools = { t = now }
        for _, p in ipairs(all) do
            local g = safe(p.call, p, "get_GameObject")
            local em = g and tostring(safe(g.call, g, "get_Name")):match("^(em%d%d%d%d)Pool$")
            local l = em and safe(p.get_field, p, "SpawnInstanceList")
            if l then E.pools[em] = (E.pools[em] or 0) + (safe(l.call, l, "get_Count") or 0) end
        end
    end
    return E.pools[E.model_of(id) or ""]
end
function E.is_out(id, l)
    if safe(l.info.call, l.info, "get_isSpawned") ~= true then return false end
    return l.inst ~= nil or safe(l.info.call, l.info, "get_isCompleted") == true or not E.one_body(id)
end
function E.one_place(id, em)                        -- (an older spot still asked for, or waiting: only the newest counts)
    for _, t in ipairs({ E.spawn_retry, E.pending_spawn }) do
        for rid in pairs(t) do if rid ~= id and E.model_of(rid) == em then t[rid] = nil end end
    end
end
-- the spots our own story has had it at in this world: all but the newest are left (E.left[em][id])
E.been, E.left = E.been or {}, E.left or {}
function E.own_spot(id)
    local em = E.model_of(id)
    local b, l = E.been[em] or {}, {}
    b[id] = true
    for k in pairs(b) do if k ~= id then l[k] = true end end
    E.been[em], E.left[em] = b, l
end
-- Rose's scenes name their actors after the scene ("em1800_SpawnInfo_c102e230_00"): with one body to share, a friend's scene must not
-- take ours out of our fight, nor bring the actor out here (our own scene does). Other kinds go by coop8_enemies_scene_actor alone.
function E.scene_spot(id) return (id:match("([^/]+)$") or id):find("_c%d+e%d+_") ~= nil end
E.told_t = E.told_t or -100
-- The host's word on where it is, a second apart at least. Whenever it is out at another spot than the host last said, the host says
-- so by itself (bots 2026-12-28, the doll at two spots for good): a guest's story moved her twice in 0.25 s and the second was
-- never answered; an older request still in the game's own queue took her body, and she came out where nobody had been told.
E.said = {}                                         -- [em] = the spot last said (nil: a word is owed)
E.hosts = is_host
E.late_t = 0
function E.say_spot(id)
    local em = E.model_of(id)
    if em then E.said[em] = id end
    if coop8_send_event then coop8_send_event("espawn " .. id) end
end
function E.tell_where(hid, now)
    if now - E.told_t <= 1 and now >= E.told_t then E.said[E.model_of(hid)] = nil return end
    E.told_t = now
    E.say_spot(hid)
end
-- The host has just taken a guest's word and asked for it at another spot (or the word waits): the old spot still has it till the game puts
-- it away, a frame or two later, and was said, 8 ms after the new one: the guest took its own back there for 1 to 3 s (review 2026-12-29).
-- 20 s at most, as long as the game keeps a request: a word for a spot not loaded here waits longer.
function E.asked_elsewhere(hid, em, now)
    for id, r in pairs(E.spawn_retry) do if id ~= hid and E.model_of(id) == em and now - r.t < 20 then return true end end
    for id, t in pairs(E.pending_spawn) do if id ~= hid and E.model_of(id) == em and now - t < 20 then return true end end
    return false
end
function E.tell_late(now)
    if now - E.late_t < 0.25 and now >= E.late_t or now - E.told_t <= 1 and now >= E.told_t then return end
    E.late_t = now
    for hid, h in pairs(E.live or {}) do
        local em = h.inst ~= nil and E.model_of(hid)
        if em and E.WALKS[em] and E.said[em] ~= hid and E.hosts() and E.one_body(hid) and not E.scene_spot(hid) and not E.asked_elsewhere(hid, em, now) then
            local e = E.tracked[hid]
            if not (e and e.dead) and safe(h.info.call, h.info, "get_isSpawned") == true
                and safe(h.info.call, h.info, "get_isCompleted") ~= true then return E.tell_where(hid, now) end
        end
    end
end
-- our one body of id's kind out at another point is put back -> "ok"; "keep": ours stays, the friend's follows; "wait": later
function E.free_body(id)
    if not E.one_body(id) then return "ok" end
    if E.scene_spot(id) then return "scene" end
    local em, now = E.model_of(id), os.clock()
    for hid, h in pairs(E.live or {}) do
        local e = E.tracked[hid]
        if hid ~= id and h.inst ~= nil and E.model_of(hid) == em and not (e and e.dead) and safe(h.info.call, h.info, "get_isCompleted") ~= true
            and coop8_enemies_force_ok(E.appear[hid], hid) and not E.scene_spot(hid) then
            local l0 = safe(E.layer0, h.inst)
            local act = coop8_enemies_body_rule(E.came_t[hid] and now - E.came_t[hid], is_host(), (E.left[em] or {})[id] == true,
                l0 ~= nil and safe(l0.call, l0, "get_Jacked") == true)
            if act == "keep" then E.tell_where(hid, now) end
            if act == "take" and safe(h.info.call, h.info, "get_isSpawned") ~= true then act = "wait" end      -- (its body in hand, still coming out)
            if act ~= "take" then return act end
            if is_host() then E.own_spot(hid) end                -- (followed to a friend's spot and on: that one is left too)
            local ok = pcall(h.info.call, h.info, "requestSuspend", nil)
            log("put back here (the friend's is at " .. id .. " now, and there is one of it): " .. hid .. " ok=" .. tostring(ok))
        end
    end
    E.one_place(id, em)
    return "ok"
end
local function spawn_here(id, l, why, back)         -- (back: put away here, see coop8_enemies_back_rule)
    if (not back and E.is_out(id, l)) or safe(l.info.call, l.info, "get_isCompleted") == true then return end
    local ap = E.appear[id] or appear_of(l.info)
    if ap ~= "" then E.appear[id] = ap end
    if not coop8_enemies_force_ok(ap, id) then
        E.spawn_retry[id] = nil
        if not E.no_force[id] then
            E.no_force[id] = true
            log("not brought out here (" .. why .. "): " .. id .. (coop8_enemies_story_char(id)
                and " (a story character: left to this game's own story)"
                or coop8_enemies_scene_actor(id) and " (a cutscene's own actor: left to this game's scene)"
                or (" (its entrance, " .. ap .. ", is left to this game's own story)")))
        end
        return
    end
    -- (its point is bringing it out by itself, its body in hand: asked now, the game dropped that body and the pool never gave
    -- it out again - Rose's castle has one em1600, and the friend's "espawn" came just as its 3.5 s delay ended here; bots
    -- 2026-12-22. Looked at again by the retries, which ask one stuck for 30 s)
    local r0 = E.spawn_retry[id]
    if coop8_enemies_spawn_busy(safe(l.info.get_field, l.info, "CurrentStateHash"), E.delay_left(l.info)) and not (r0 and os.clock() - r0.t > 30) then
        if not r0 then
            E.spawn_retry[id] = { n = 0, t = os.clock() }
            log("coming out here by itself (" .. why .. "): " .. id)
        end
        return
    end
    local st = spawn_state()
    if not st then return end
    local fb = E.free_body(id)
    if fb ~= "ok" then
        E.spawn_retry[id] = nil
        if fb == "wait" then E.one_place(id, E.model_of(id)) E.pending_spawn[id] = os.clock() return end      -- (it holds our player)
        log("not brought out here (" .. (fb == "scene" and "a scene's own actor, and there is one body of it" or "we host: ours stays where it is") .. "): " .. id)
        return
    end
    if is_host() and E.one_body(id) then
        E.own_spot(id)
        if not r0 then E.say_spot(id) end      -- (said back: two words may have crossed)
    end
    E.came_t[id] = nil
    E.spawn_applying[id] = os.clock()
    E.spawn_t = E.spawn_applying[id]
    local ok = pcall(l.info.call, l.info, "requestSpawn", st, nil)
    E.presence.applied = E.presence.applied + 1
    -- requestSpawn can return without the enemy coming out (pool full, see SPAWN_RETRIES): looked at again, asked again
    local r = E.spawn_retry[id]
    if not r then E.spawn_retry[id] = { n = 0, t = os.clock() } else r.t = os.clock() end
    log("brought out here (" .. why .. "): " .. id .. " ok=" .. tostring(ok) .. (r and (" (try " .. (r.n + 1) .. ")") or ""))
end
E.spawn_here = spawn_here    -- (dev test t_spawn_busy_ask)
-- A spawn point that finished in one game (its enemy killed, or an event actor whose scene is over) finishes in the
-- other too (2026-11-27: c02_1_IntroductionArea_01/em1240_SpawnInfo_Event_01 "done" in the owner's game, still out
-- and parked at y=-100 in the bot's). Only an enemy that is asleep here is finished this way; an awake one dies
-- through "ekill" (its health), never by being switched off under a player.
--   edone <id>
E.done = E.done or {}
E.pending_done = E.pending_done or {}
E.done_copy = E.done_copy or {}          -- [id]: finished by the friend while it was our copy of theirs, still to be finished here
-- the spawn points we told the friend were killed or finished here ("ekill" / "edone"): looked at again after our
-- Restart (E.recheck, see recheck_ours)
E.mine = E.mine or {}
E.recheck = E.recheck or {}
local KILL_STATE = nil
local function kill_state()
    if KILL_STATE == nil then
        local td = sdk.find_type_definition("app.Spawn.SpawnStateName")
        local f = td and td:get_field("Kill")
        KILL_STATE = f and safe(f.get_data, f, nil) or false
    end
    return KILL_STATE
end
-- A cutscene's own actors: spawn points named "..._EV_<n>" (c02_1_Barn_Event_03/em1240_EV_00, the hand-bite
-- scene's lycan). Each game's scene brings them out and puts them away itself, so they are never shared as
-- finished: a "finished" from a game that is past the scene removed the lycan from the scene in a game that hadn't
-- played it yet (playtest 2026-11-29). Fights in event folders ("..._SpawnInfo_Event_00") are shared as before.
function coop8_enemies_scene_actor(id)
    local name = tostring(id):match("/([^/]+)$") or tostring(id)
    return name:find("_EV_%d+$") ~= nil
end
-- A "finished" from the friend's game for an enemy that wasn't out here yet is remembered (E.pending_done) and
-- applied when it comes out. But an enemy that comes out DURING a scene here is that scene's actor: removing it
-- emptied the scene (playtest 2026-11-29: the hand-bite scene's lycan, the church scene's big em1060, in the game
-- that was behind). So: "wait" while loading or while a scene runs, "drop" once it came out in a scene, else "apply".
E.out_in_scene = E.out_in_scene or {}
function coop8_enemies_pending_done_action(settled, scene_now, out_in_scene)
    if out_in_scene then return "drop" end
    if not settled or scene_now then return "wait" end
    return "apply"
end
coop8_enemies_done_now = coop8_enemies_pending_done_action      -- (the same rule when the enemy is already out here)
-- An awake one is left alone, but for the friend's own (2026-12-22, bots in Shadows of Rose's doll house: a doll finished in
-- the game that ran it, and the other game's copy of it stood up on its own AI). Dead here: its body lies there, the
-- game takes it away. st = { awake, animal, copy = the game that says so runs it, dead, held = it holds a player }. Pure.
function coop8_enemies_done_rule(st)
    if not st.awake or st.animal then return "finish" end
    if st.staged and st.dead then return "finish" end          -- (Heisenberg: his body never goes by itself)
    if not st.copy or st.dead then return "leave" end
    return st.held and "wait" or "finish"
end
-- Heisenberg takes no kill at all (his finale's scene takes him away, in the game that played it): he stood on here, and could have
-- begun his finale a second time (bots 2026-12-23). Switched off: the story is past him.
local function take_away(inst)
    if safe(inst.call, inst, "get_DrawSelf") == false and safe(inst.call, inst, "get_UpdateSelf") == false then return end
    safe(inst.call, inst, "set_DrawSelf", false) safe(inst.call, inst, "set_UpdateSelf", false)
    log("his fight is over: taken away here")
end
local function done_here(id, l, why)
    if safe(l.info.call, l.info, "get_isCompleted") == true then return true end
    if safe(l.info.call, l.info, "get_isSpawned") ~= true then return false end     -- not out here: wait
    local inst = safe(l.info.call, l.info, "get_spawnInstance")
    local awake = inst ~= nil and safe(inst.call, inst, "get_DrawSelf") == true and safe(inst.call, inst, "get_UpdateSelf") == true
    -- background animals (em30xx: crows, goats, chickens; folders "AnimalSet") are no fight: finished awake too
    local animal = id:find("AnimalSet", 1, true) ~= nil or id:find("/em30%d%d") ~= nil
    local e, pp = E.tracked[id], E.puppets[id]
    local l0 = pp and inst and E.layer0(inst)
    local copy = E.done_copy[id] == true or pp ~= nil and e ~= nil and pp.e == e and (pp.from or 1) == (coop8_slot or 1)
            -- (their copy when they said so, whoever has it now)
    local act = coop8_enemies_done_rule({ awake = awake, animal = animal, copy = copy, staged = e ~= nil and e.staged == true,
        dead = e ~= nil and e.dead == true, held = l0 ~= nil and safe(l0.call, l0, "get_Jacked") == true and pp.ep_buf ~= nil })
    E.done_copy[id] = act == "wait" or nil
    if act == "wait" then return false end
    if act == "leave" then log("not finished here (" .. why .. "): " .. id .. " is awake here") return true end
    E.spawn_applying[id] = os.clock()
    local ok = pcall(l.info.call, l.info, "requestKill", nil)
    log("finished here (" .. why .. "): " .. id .. " ok=" .. tostring(ok))
    if e and e.staged and inst then take_away(inst) end
    return true
end
-- After our Restart (see "Our world restarts" below) every spawn point we told the friend was killed or finished is
-- looked at again in our new world, once it is loaded here and our world is steady: settled, and the friend's story
-- steps all taken here (coop8_story_pending_count). After a Restart our story catches up with the friend's, and those
-- steps finish spawn points again (bot B, 2026-12-02: 20 finished at the load, 88 seventeen seconds after it had
-- settled; looked at 2 s after settling, 41 were taken back, kills before the checkpoint among them). The friend kept
-- them (eworld retry); one not finished here for RECHECK_HOLD s of steady world was undone by our Restart (killed after
-- the checkpoint), and the friend forgets it. One not seen in RECHECK_FOR s (its area not loaded here) is left as it is.
--   eundo <id>
local RECHECK_HOLD, RECHECK_FOR = 10.0, 600.0
function coop8_enemies_recheck(r, steady, here, finished, now)
    if now - r.t > RECHECK_FOR then return "drop" end
    if not (steady and here) then r.nc = nil return "wait" end
    if finished then return "keep" end
    r.nc = r.nc or now
    if now - r.nc >= RECHECK_HOLD then return "undo" end
    return "wait"
end
local function recheck_ours(now, settled)
    local steady = settled and (coop8_story_pending_count == nil or coop8_story_pending_count() == 0)
    for id, r in pairs(E.recheck) do
        local l = E.live and E.live[id]
        local e = E.tracked[id]
        local fin = l ~= nil and (safe(l.info.call, l.info, "get_isCompleted") == true or (e ~= nil and e.dead == true))
        local act = coop8_enemies_recheck(r, steady, l ~= nil, fin, now)
        if act == "undo" then
            E.recheck[id], E.mine[id] = nil, nil
            if coop8_send_event then coop8_send_event("eundo " .. id) E.presence.sent = E.presence.sent + 1 end
            log("our Restart brought back " .. id .. ": the friend's game forgets its kill / finish")
        elseif act ~= "wait" then
            E.recheck[id] = nil
        end
    end
end
-- a spawn point that has come out here since the last look: said, or it was our own doing on the friend's word
local function came_out(id, now)
    local ap = E.spawn_applying[id]
    if ap and now - ap < 10 then E.spawn_applying[id] = nil return end
    if coop8_send_event then E.say_spot(id) E.presence.sent = E.presence.sent + 1 end
    E.came_t[id] = os.clock()                       -- (our own story's: an older word for its one body is over)
    if E.one_body(id) then E.own_spot(id) E.one_place(id, E.model_of(id)) end
end
local presence_t = 0
local function poll_presence(now)
    if now - presence_t < 0.25 then return end
    presence_t = now
    local first = next(E.spawned) == nil
    local settled = coop8_settled == nil or coop8_settled(now) == true      -- (coop8_story.lua)
    -- What walks (one body) and has just come out is noted before any waiting word is acted on: the points come in no fixed order, and
    -- with the word first ours was put away as it came out and both spots were said in one ms (bots 2026-12-29).
    local fresh = {}
    if not first and (next(E.pending_spawn) ~= nil or next(E.spawn_retry) ~= nil) then
        for id, l in pairs(E.live or {}) do
            if E.spawned[id] == false and E.WALKS[E.model_of(id) or ""] and E.is_out(id, l) then E.spawned[id], fresh[id] = true, true came_out(id, now) end
        end
    end
    for id, l in pairs(E.live or {}) do
        local sp = E.is_out(id, l)
        local was = E.spawned[id]
        if fresh[id] then was = false elseif sp and was == false and not first then came_out(id, now) end
        E.spawned[id] = sp
        local dn = safe(l.info.call, l.info, "get_isCompleted") == true
        if dn and E.done[id] == false and not first and not coop8_enemies_scene_actor(id) then
            local ap = E.spawn_applying[id]
            if not (ap and now - ap < 10) and coop8_send_event then
                coop8_send_event("edone " .. id) E.mine[id] = true E.presence.sent = E.presence.sent + 1
            end
        end
        E.done[id] = dn
        -- gone again here: the next time it comes out is judged afresh (review M3, 2026-11-29: once it had come out in
        -- a scene, every later "finished" from the friend for it was dropped for the whole session)
        if not sp and E.out_in_scene[id] then E.out_in_scene[id] = nil end
        local pd = E.pending_done[id]
        if pd then
            local scene_now = coop8_event_running ~= nil and coop8_event_running(now) == true
            if sp and was == false and scene_now then E.out_in_scene[id] = true end
            local act = coop8_enemies_pending_done_action(settled, scene_now, E.out_in_scene[id] == true)
            if act == "drop" then
                E.pending_done[id], E.done_copy[id] = nil, nil
                log("kept here (it came out in a scene here, the scene's own): " .. id)
            elseif act == "apply" then
                -- 10 min: a point that isn't out here yet may come out later (the player walks into its zone)
                if now - pd > 600 or done_here(id, l, "the friend's game finished it before it was out here") then E.pending_done[id], E.done_copy[id] = nil, nil end
            end
        end
        local r = E.spawn_retry[id]
        if r then
            if sp or dn then
                if r.n > 0 then log("came out here after " .. r.n .. " more tries: " .. id) end
                E.spawn_retry[id] = nil
            elseif coop8_enemies_spawn_now(settled, E.spawn_t, os.clock()) then
                local act = coop8_enemies_retry_rule(r.n, now - r.t, E.unseen[id] and os.clock() - E.unseen[id],
                    coop8_enemies_spawn_busy(safe(l.info.get_field, l.info, "CurrentStateHash"), E.delay_left(l.info)))
                if act == "ask" then r.n = r.n + 1 spawn_here(id, l, "it didn't come out yet")
                elseif act == "stop" then
                    -- get_isLatestRequestFaild (the game's spelling) = the game refused the request (bot test
                    -- 2026-11-28: a court lycan asked from script in the walking game itself was refused too)
                    log("never came out here: " .. id .. " (game refused: " .. tostring(safe(l.info.call, l.info, "get_isLatestRequestFaild")) .. ")")
                    E.spawn_retry[id], E.gave_up[id] = nil, true
                end
            end
        end
        -- put away here, and the friend's near us
        local c = os.clock()
        if sp and not dn and l.inst == nil and E.unseen[id] and c - E.unseen[id] < 1.0 and not E.one_body(id)
            and not coop8_enemies_spawn_busy(safe(l.info.get_field, l.info, "CurrentStateHash"), E.delay_left(l.info)) then
            local b, at = E.put_back[id] or { t = c }, E.unseen_at[id]
            E.put_back[id] = b
            local me = at and player()
            local mp = me and pos_of(me)
            local d = mp and ((at[1] - mp.x) ^ 2 + (at[2] - mp.y) ^ 2 + (at[3] - mp.z) ^ 2) ^ 0.5 or nil
            if coop8_enemies_back_rule({ away = c - b.t, d = d, asked = b.asked and c - b.asked }) and coop8_enemies_spawn_now(settled, E.spawn_t, c)
                and not (coop8_event_running and coop8_event_running(now) == true) then
                b.asked = c
                spawn_here(id, l, "put away here, still out at the friend's side", true)
            end
        elseif E.put_back[id] then E.put_back[id] = nil end
        -- the friend's waiting spawns: only once this game has settled, and one per look (0.25 s), never a burst
        local want = E.pending_spawn[id]
        if want and coop8_enemies_spawn_now(settled, E.spawn_t, os.clock()) then
            E.pending_spawn[id] = nil
            if now - want < 120 then spawn_here(id, l, "the friend's game brought it out before it was loaded here") end
        end
    end
    for id in pairs(E.spawned) do if not (E.live or {})[id] then
        E.spawned[id], E.done[id] = nil, nil
        local em = E.model_of(id)                        -- (its area is gone: a load, or far behind us)
        if E.been[em] then E.been[em][id], E.left[em][id] = nil, nil end
    end end
    if next(E.recheck) ~= nil then recheck_ours(now, settled) end
end
E.poll_presence = poll_presence

-- our player went down / is up again: the friend's game is told once (see coop8_enemies_down_rule)
local function tell_down()
    local down = coop8_revive ~= nil and coop8_revive.downed == true
    if down == (E.down_said == true) or not coop8_send_event then return end
    E.down_said = down
    coop8_send_event("edown " .. (down and "1" or "0"))
end

-- Health and deaths -------------------------------------------------------------------------------------------
-- Our player grabbed and the friend hits the one holding them: it lets go (2026-12-15; a grab played out for 2.3-7.5 s
-- whatever the friend did). The grab is the enemy's app.GrappleEventController (one of its ~14 children, the one with a
-- requester and an opponent). Its interruptGrapple did nothing (isInterruptable is false for a lycan's);
-- forceEndGrapple freed the player within a frame or two, standing, in every grab tried. Called on the game's own
-- update, not from the event. Ordinary enemies only: a boss's grab is part of its fight's script and plays out.
local RESCUE_KINDS = { em1240 = true, em1280 = true, em1250 = true, em1251 = true, em1270 = true, em1030 = true, em1031 = true, em1032 = true }
function coop8_enemies_rescue_kind(id)
    return RESCUE_KINDS[id:match("/(em%d+)") or ""] == true
end
-- The grab on our player ended (held_by: only that enemy's, its GameObject; nil: whoever's). On the game's update only.
-- Also for a killing grab once we are got up (coop8_revive.lua). True if there was one.
function coop8_enemies_end_grab(held_by)
    local me = player()
    if not me then return false end
    local ma, ha = me:get_address(), held_by and held_by:get_address()
    for _, c in ipairs(find_all("app.GrappleEventController") or {}) do
        local op = safe(c.get_field, c, "<grappleOpponent>k__BackingField")
        -- (that enemy's: whoever it is on, also nobody yet)
        local rq = (ha ~= nil or op and op:get_address() == ma) and safe(c.get_field, c, "<grappleRequester>k__BackingField")
        if rq and (ha == nil or rq:get_address() == ha) then return pcall(c.call, c, "forceEndGrapple") end
    end
    return false
end
-- The grabs an enemy still counts as in, though nothing plays them, taken off its list (app.CharacterStatus). On the game's update only.
local function forget_grab(e)
    local st = e.up:call("get_think"):get_field("CharacterStatus")
    local list, hs = st:get_field("PlayingGrappleSelfList"), {}
    for i = 0, (list and list:call("get_Count") or 0) - 1 do hs[#hs + 1] = list:call("get_Item", i) end
    for _, h in ipairs(hs) do st:call("removePlayingGrappleEventSelf(System.UInt32)", h) end
    return #hs
end
-- An enemy's own half of a grab, all of it: off its list, its scene ended, its actions afresh. On the game's update only.
local function end_half(e)
    local n, ended = forget_grab(e), false
    local c = e.go:call("getComponent(System.Type)", sdk.typeof("app.EventActionController"))
    if c and c:call("isActive") == true then ended = pcall(c.call, c, "endForceActiveTask") end
    e.up:call("get_actionUpdater"):call("restart")
    return n, ended
end
E.rescue = {}          -- enemy id -> { why, forget, hard }: a grab to end at the next UpdateBehavior
local function rescue_check(e)
    if not coop8_enemies_rescue_kind(e.id) or E.puppets[e.id] or (coop8_revive and coop8_revive.downed) then return end
    local me = player()
    local mo = me and safe(me.call, me, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l0 = mo and safe(mo.call, mo, "getLayer", 0)
    if l0 and safe(l0.call, l0, "get_Jacked") == true then E.rescue[e.id] = {} end
end
re.on_application_entry("UpdateBehavior", function()
    if coop8_enemies_gen ~= GEN then return end
    if next(E.rescue) == nil then return end
    local all = E.rescue
    E.rescue = {}
    for id, r in pairs(all) do                       -- (one an enemy: a single one was written over by the next enemy's, review 2026-12-24)
        local ok, err = pcall(function()
            if not validate(os.clock()) then return end
            local e = E.tracked[id]
            if e and r.lift then
                local n, ended = end_half(e)                -- (its scene played on: it stood there for good, run by both games)
                local mc = e.go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
                mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(r.lift.x, r.lift.y, r.lift.z), e.go:call("get_Transform"):call("get_Rotation"))
                log("its grab ended under the floor, up again (" .. n .. " off its list, its scene's half ended " .. tostring(ended) .. "): " .. id)
            elseif e and r.hard then                     -- (the grab's own end did nothing: every part of it, from the enemy's side)
                local n, ended = end_half(e)
                log(tostring(r.why) .. " (made to: " .. n .. " off its list, its scene's half ended " .. tostring(ended) .. "): " .. id)
            elseif e and r.forget then
                log("its grab is long over, " .. forget_grab(e) .. " taken off its list: " .. id)
            elseif e and coop8_enemies_end_grab(e.go) then
                log(r.why or ("the friend hit " .. id .. ", which held us: it lets go"))
                E.rescues = (E.rescues or 0) + 1
            end
        end)
        if not ok then log("rescue: " .. tostring(err)) end
    end
end)

-- A grab that got cut off. An enemy counts as in its grab from the moment it asks for one, a little before anybody is held: handed to the
-- friend's game in between, the grab here never went on, and for as long as an enemy is in one the game keeps its own AI off
-- (app.ExternalGoal). It stood still for good once it ran here again: Heisenberg's blade-lock on a mech, so his finale never came (bots
-- 2026-12-23). So one in a grab here isn't handed over, and one that was, with nobody held for a second, has its grab ended. The same without any
-- hand-over: the friend's hit, put on him in the middle of the blade-lock, broke it off for our player only (bots, the same evening). Pure.
function coop8_enemies_grab_cut(in_grab, driven, since, now, ours)
    return in_grab == true and driven ~= true and since ~= nil and now - since > (ours and 2.0 or 1.0)
end
-- Ending it can come to nothing: the grab's own controller is gone, or never began (Rose's em1500_SpawnInfo_02#2 stood there for 8 minutes with
-- its AI off, bots 2026-12-24). After two tries the enemy is told so itself. n: tries so far. Pure.
function coop8_enemies_cut_forget(n) return (n or 0) >= 2 end
function E.in_own_grab(e)
    local th = e.up:call("get_think")
    local st = th and th:get_field("CharacterStatus")
    return st ~= nil and st:call("get_isInGrappleEventSelf") == true
end
-- Rose's enemies drag her into the floor in their killing grab and go down with her (a mannequin stayed 2.4 m under it, bots 2026-12-30). Not a
-- lycan, whose grab may well end lower than it began. Pure.
function coop8_enemies_sinks(id) return tostring(id):find("/em1[45]%d%d") ~= nil end
-- So it goes back to where it was BACK_FAR off, on its own way there: ground it stood on, and room for the friend to come (put up on the spot,
-- it had the one who was down again within a second). trail: where it has been, the oldest first, p: where it is now
--   -> a place of the trail, or nil: it isn't under the floor (straight down from there, steeper than any stairs it came down). now: also if it was in the last seconds (a copy is drawn up again on the
-- friend's word while its body is still below: it came out there once it ran here). Pure.
local BACK_FAR, SUNK_AGO = 4.0, 3.0
function coop8_enemies_back_to(trail, p, now)
    local function sunk(q)
        for _, t in ipairs(trail) do
            if coop8_revive_sunk(q, t) and (t.y - q.y) ^ 2 > (t.x - q.x) ^ 2 + (t.z - q.z) ^ 2 then return true end
        end
        return false
    end
    if not sunk(p) then
        local was = nil
        for i = #trail, 1, -1 do
            local t = trail[i]
            if not now or not t.t or now - t.t > SUNK_AGO then break end
            if sunk(t) then was = t break end
        end
        if not was then return nil end
        p = was
    end
    for i = #trail, 1, -1 do
        if (trail[i].x - p.x) ^ 2 + (trail[i].z - p.z) ^ 2 >= BACK_FAR ^ 2 then return trail[i] end
    end
    return trail[1]
end
-- It leaves its victim (the grab over here, or taken over from a friend who is down): back, at the next update.
function E.sink_back(id, e)
    if not coop8_enemies_sinks(id) or not e.trail or not coop8_revive_sunk then return end
    local p = e.go:call("get_Transform"):call("get_Position")
    local to = coop8_enemies_back_to(e.trail, p, E.puppets[id] and os.clock() or nil)
    if to then E.rescue[id], e.trail = { lift = to }, { to } end
end
local function sink_look(id, e, in_grab)
    if not coop8_enemies_sinks(id) then return end
    if in_grab then e.sink_in = true return end
    if e.sink_in then e.sink_in = nil E.sink_back(id, e) end
    if E.rescue[id] then return end
    local p, l = e.go:call("get_Transform"):call("get_Position"), e.trail or {}
    local n = l[#l]
    if not n or (n.x - p.x) ^ 2 + (n.y - p.y) ^ 2 + (n.z - p.z) ^ 2 > 0.25 then l[#l + 1] = { x = p.x, y = p.y, z = p.z } end
    l[#l].t = os.clock()                               -- (last there)
    if #l > 40 then table.remove(l, 1) end
    e.trail = l
end
local function grab_look(id, e, now)
    if e.dead or e.grab_look and now - e.grab_look < 0.2 and now >= e.grab_look then return end
    e.grab_look = now
    E.stab_look(id, e)
    E.final_look(id, e)
    E.part_look(id, e)
    local ok, on = pcall(E.in_own_grab, e)
    pcall(sink_look, id, e, ok and on)
    if not ok or not on then e.grab_t, e.grab_copy, e.cut_n = nil, nil, nil return end
    e.grab_copy = e.grab_copy or E.puppets[id] ~= nil
    local me = player()
    local function driven(go)
        local mo = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l = mo and safe(mo.call, mo, "getLayer", 0)
        return l ~= nil and safe(l.call, l, "get_Jacked") == true
    end
    local d = driven(e.go) or driven(me) or coop8_event_running ~= nil and coop8_event_running(now) == true
    if d or not e.grab_t then e.grab_t = now end
    if d then e.cut_n = nil end
    if coop8_enemies_grab_cut(on, d, e.grab_t, now, not e.grab_copy) then
        e.grab_t = now
        if not E.rescue[id] then E.rescue[id] = { why = "its grab here was cut off, ended: " .. id, forget = coop8_enemies_cut_forget(e.cut_n) } end
        e.cut_n = (e.cut_n or 0) + 1
    end
end

-- The game can forbid an enemy to die (bosses: held at 1 health until their last phase; each asker is kept on the
-- enemy's order, app.EnemyOrder.ForbidDieRequester). A boss that has died in the friend's game has had its say there, and
-- our copy's AI, which would lift it, is off: it stayed at 1 health for good (bot test 2026-12-15, a lycan so held).
-- So every asker is taken off before the friend's kill lands - on a copy that follows the friend's only: one our own
-- game runs is in its fight here, and a kill from the friend's early-dead copy must not end it before its last phase.
local function order_of(e)
    local comps = safe(e.go.call, e.go, "get_Components")
    for _, c in ipairs(comps and coop8_elements(comps) or {}) do
        local td = c:get_type_definition()
        if td and td:get_method("get_enemyOrder") then return safe(c.call, c, "get_enemyOrder") end
    end
end
local function allow_death(e)
    if not E.puppets[e.id] then return end
    local o = order_of(e)
    if not o or safe(o.call, o, "get_hasForbidDieRequest") ~= true then return end
    local l = safe(o.get_field, o, "ForbidDieRequester")
    local n = l and tonumber(safe(l.call, l, "get_Count")) or 0
    local who = {}
    for i = 0, n - 1 do who[#who + 1] = safe(l.call, l, "get_Item", i) end
    for _, g in ipairs(who) do pcall(o.call, o, "removeForbidDie", g) end
    log("held alive by the game (" .. n .. " asked for it): lifted, the friend killed it; still held: "
        .. tostring(safe(o.call, o, "get_hasForbidDieRequest")))
end
-- A boss that only its weak points let be hurt takes no such hit at all (Heisenberg em1310, the armoured Urias em1061: bots
-- 2026-12-15: dead in B's game, at 35000 of 100000 for good in A's, whose game then ran it by itself again). So a kill that
-- hasn't landed in KILL_LANDS s is made with its health: not on one our own game runs and still forbids to die (allow_death).
local KILL_LANDS = 0.5
-- the health set where the friend's hit landed weaker: never the end of one its own game holds alive (a boss at 1, for his scene;
-- review 2026-12-23)
function coop8_enemies_set_to(target, held) return held and math.max(target, 1) or target end
function coop8_enemies_kill_step(kill_t, now, dead, copy, held)
    if not kill_t then return "none" end
    if dead then return "done" end
    if now - kill_t < KILL_LANDS then return "wait" end
    return (held and not copy) and "done" or "health"
end
local function finish_kill(e, dead, now)
    if not e.kill_t then return end
    local copy = E.puppets[e.id] ~= nil
    local o = not dead and not copy and now - e.kill_t >= KILL_LANDS and order_of(e) or nil
    local act = coop8_enemies_kill_step(e.kill_t, now, dead, copy, o ~= nil and safe(o.call, o, "get_hasForbidDieRequest") == true)
    if act == "wait" then return end
    e.kill_t = nil
    if act ~= "health" then return end
    e.friend_kill_t = now
    local mx = safe(e.dc.call, e.dc, "get_maxHealth") or 1
    local ok = pcall(e.dc.call, e.dc, "setHealth(System.Single, System.Single)", 0.0, mx + 0.0)
    log("the friend's kill did nothing to " .. e.id .. ": its health taken, ok=" .. tostring(ok) .. " dead=" .. tostring(safe(e.dc.call, e.dc, "get_isDead")))
end
-- The friend's kill or hit is made with the game's own damage, from OUR player: with no player out (a load, a scene that
-- parks it) it was asked with no attacker at all (audit 2026-12-18). It waits till we're in play: a kill is kept
-- (E.pending_kill, looked at by poll), a hit is left to the next one.
function coop8_enemies_kill_now(in_play, has_player) return in_play == true and has_player == true end
-- Where an enemy's health goes when a friend's "ehp" comes. The health alone isn't enough: two players hitting it at the same moment both
-- came to the same number, neither saw the other's hit in it, and one hit was lost (bots 2026-12-23, two mech cannons; over Steam every
-- pair of shots within the way there and back). So their own damage comes along ("ehd") and is taken off ours.
--   mine: its health here; landing: the value a hit of theirs is still bringing it to (nil: none); hp, did: the friend's word (did nil: an
--   older game)      -> the value it goes to, or nil: nothing to do
function coop8_enemies_land(mine, landing, hp, did)
    local base = landing and math.min(mine, landing) or mine
    local to = did and math.max(0, math.min(hp, base - did)) or hp
    return to < base - 0.5 and to or nil
end
-- With 3 or 4 players the words of two friends can come in another order than they were said. B's health already had C's hit in it, and came
-- here before C's own word: down to B's value, then C's hit off that again (known since 2026-12-23, fixed 2026-12-27). So each game numbers
-- its hits ("ehn": <game> is a name it gives itself) and says which others it had heard for that enemy by then; a word that knows of a hit
-- we haven't heard waits for it, MAX_WAIT at most. A hit that comes after that is in the health we took: it isn't taken off again. Each
-- friend's own damage ("ehd") is kept apart till its "ehp" is there (one place for all: two friends' words between each other lost one).
-- Only the rule: nothing of the game in it.
--   coop8_enemies_word(o, id, own)               the word to say before a health; own: with a hit of ours
--   coop8_enemies_hear(o, text, from, now, land, at_once)  one of these words; at_once: a boss counted by hits alone (coop8_enemies_part_hit:
--                                                 the order says nothing there, and no hit of hers is in a health we took). A health
--                                                 told without a hit (a join, the world check) never waits either: it is all of it; land({ id, hp, did, from }) when its turn has come. false: another word
--   coop8_enemies_wait(o, now, land)              the ones that have waited long enough
function coop8_enemies_order(me) return { me = me, n = 0, mine = {}, heard = {}, pre = {}, did = {}, q = {}, MAX_WAIT = 1.0 } end
function coop8_enemies_word(o, id, own)
    if own then o.n = o.n + 1 o.mine[id] = o.n end
    local t = { "ehn", id, o.me, own and o.n or 0 }
    if not own and o.mine[id] then t[#t + 1] = o.me .. ":" .. o.mine[id] end      -- (our own hits are in this health as well)
    for who, n in pairs(o.heard[id] or {}) do t[#t + 1] = who .. ":" .. n end
    return table.concat(t, " ")
end
function coop8_enemies_wait(o, now, land)
    local i, held = 1, {}
    while i <= #o.q do
        local w = o.q[i]
        local key, h = w.from .. " " .. w.id, o.heard[w.id] or {}
        local ready = not held[key]
        if ready and w.did and not w.at_once and now - w.t < o.MAX_WAIT then
            for who, n in pairs(w.after) do if who ~= o.me and (h[who] or 0) < n then ready = false end end
        end
        if ready then
            table.remove(o.q, i)
            o.heard[w.id] = h
            for who, n in pairs(w.after) do if who ~= o.me then h[who] = math.max(h[who] or 0, n) end end
            if w.n > 0 then
                if w.n > (h[w.who] or 0) then h[w.who] = w.n elseif w.did and not w.at_once then w.did = 0 end
            end
            i, held = 1, {}
            land(w)
        else held[key], i = true, i + 1 end
    end
end
function coop8_enemies_hear(o, text, from, now, land, at_once)
    from = from or 1
    local id, who, n, after = text:match("^ehn (%S+) (%S+) (%d+)(.*)$")
    if id then
        local t = {}
        for k, v in after:gmatch("(%S+):(%d+)") do t[k] = math.tointeger(tonumber(v)) end
        o.pre[from] = { id = id, who = who, n = math.tointeger(tonumber(n)), after = t }
        return true
    end
    local did_id, d = text:match("^ehd (%S+) (-?[%d%.]+)$")
    if did_id then o.did[from] = { id = did_id, d = tonumber(d) } return true end      -- (for the "ehp" right behind it, from the same friend)
    local hid, hp = text:match("^ehp (%S+) (-?[%d%.]+)$")
    if not hid then return false end
    local p, did = o.pre[from], o.did[from]
    o.pre[from], o.did[from] = nil, nil                -- (used once, also when this one can't be put on now)
    if p and p.id ~= hid then p = nil end
    o.q[#o.q + 1] = { id = hid, hp = tonumber(hp), did = did and did.id == hid and did.d or nil, from = from, t = now, at_once = at_once,
                      who = p and p.who, n = p and p.n or 0, after = p and p.after or {} }
    coop8_enemies_wait(o, now, land)
    return true
end
E.order = prev_E and prev_E.order or coop8_enemies_order(string.format("%x%s", math.floor(os.time() + os.clock() * 1000) % 0x100000, tostring({}):sub(-5)))
-- A boss with a stop in his health. Heisenberg's own hits stop him at OnFootBattle_Health (9000: he throws a player out of their mech and
-- the fight goes on on foot) and then at 1 (his finale kills him): his own code sees to it (calcDamage; isEnableDie is always false). What
-- the mod puts on him went past it: he was dead at the end of the mech part and the story stood still (bots 2026-12-23).
--   mine: his health here, to: where the friend's hit would bring it, theirs: his health there, stop: his stop or nil (anybody else)
--   -> where it goes, or nil: nothing to do. (Theirs not at the stop yet: one above it, as his own code holds him during a flinch.)
function coop8_enemies_stop_at(mine, to, theirs, stop)
    if not stop then return to end
    if mine > stop then to = math.max(to, theirs <= stop and stop or stop + 1)
    elseif theirs > stop then return nil                   -- (their hit is from before his turn: he takes nothing across it)
    else to = math.max(to, 1) end
    return to < mine - 0.5 and to or nil
end
-- (on foot a friend's "dead" is his finale, played there: the story waits for him to be dead here too)
function coop8_enemies_kill_ok(mine, stop) return stop == nil or (mine ~= nil and mine <= stop + 0.5) end
local function stop_of(e)
    return safe(function()
        local c = e.up:call("get_characterCore")
        if not coop8_enemies_spot_needed(c:get_type_definition():get_full_name()) then return nil end
        return c:get_field("MyDirective"):get_field("OnFootBattle_Health")
    end)
end
-- What our own player took from it since the last word, or nil; from here on that is told (each hit once: also while a friend's hit is still
-- landing, when only the target was known and the same hit was told at every look - bots 2026-12-23). Pure but for e.
function coop8_enemies_tell(e, hp)
    local known = e.target or e.hp
    if not hp or not known or hp >= known - 0.5 then return nil end
    e.hp = hp
    if e.target then e.target = hp end
    return known - hp
end
-- ours: our player did it. A drop neither player made (a hazard, a script) happens in both games by itself: only the health goes over,
-- as added damage it was taken off twice (review 2026-12-23).
local function tell_hit(id, e, hp, now, ours)
    local did = coop8_enemies_tell(e, hp)
    if not did then return end
    e.sent_t = now
    local function tell()
        if many() then coop8_send_event(coop8_enemies_word(E.order, id, ours == true), true) end
        if ours then coop8_send_event(string.format("ehd %s %.1f", id, did)) end
        coop8_send_event(string.format("ehp %s %.1f", id, hp))
        E.sent = E.sent + 1
    end
    if coop8_send_event then
        if ours and coop8_join_our_hit then coop8_join_our_hit(tell) else tell() end      -- (told while joining too: coop8_join.lua)
    end
end
-- Heisenberg's form (0 in the mech fight, 1 on foot, 2 his finale) goes by his health, but only his own damage code moves it on: his health
-- set by us left it behind, and his finale, which waits for form 2, never came. Pure.
function coop8_enemies_form_due(form, due, other, since, now)
    if other or not form or not due or due <= form then return nil end
    return since and now - since > 1.0 and "move" or "wait"
end
local function form_look(id, e, now, dead)
    local core = safe(e.up.call, e.up, "get_characterCore")
    if e.staged == nil then e.staged = core ~= nil and coop8_enemies_spot_needed(core:get_type_definition():get_full_name()) end
    if not e.staged or not core then return end
    local form = safe(core.call, core, "get_formStep")
    local act = coop8_enemies_form_due(form, safe(core.call, core, "checkFormHealthRange"), dead or E.puppets[id] ~= nil, e.form_t, now)
    e.form_t = act == "wait" and (e.form_t or now) or nil
    if act == "move" then
        local ok = pcall(core.call, core, "FormChange(System.Int32)", form + 1)      -- (the form to change to; the one he is in did nothing)
        log("his health was ahead of him: form " .. tostring(form) .. " -> " .. tostring(safe(core.call, core, "get_formStep")) .. ", ok=" .. tostring(ok))
    end
end
-- Damage put on an enemy by the mod. The game keeps it (DamageController.ManualDamageInfo) until the enemy's next update has worked it
-- in; when that throws, it stays, throws again every frame, and every part of the enemy after its damage part - its thinking, its
-- body, its actions - is skipped: it stands frozen for good (Heisenberg in the mech fight, bots 2026-12-23: his calcDamage asks which
-- spot was hit, DamageUserData, and ours had none). So his gets a blank one (no weak spot), and any that is still there half a second
-- later is taken off again (its health is then set, see poll).
function coop8_enemies_spot_needed(core) return core == "app.Em1310.Em1310Core" end
function coop8_enemies_hit_stuck(there, put_t, now) return there == true and put_t ~= nil and now - put_t > 0.4 end
function coop8_enemies_hurt(e, from, amount)
    e.put_t = os.clock()
    local ok = pcall(e.dc.call, e.dc, "addManualDamage(via.GameObject, System.Single)", from, amount + 0.0)
    if ok and coop8_tough_exact then pcall(coop8_tough_exact, e.dc) end      -- (as it was sent: coop8_tough.lua)
    if ok then pcall(function()
        local core = e.up:call("get_characterCore")
        if not coop8_enemies_spot_needed(core and core:get_type_definition():get_full_name()) then return end
        local info = e.dc:get_field("ManualDamageInfo")
        if info and info:call("get_DamageUserData") == nil then
            info:call("set_DamageUserData", sdk.create_instance("app.DamageUserData"))
        end
    end) end
    return ok
end
-- A copy's own body still starts moves here (a flinch, a change of form, its entrance as it was taken over), and the copy plays the
-- friend's clips over them. Such a move waits for its own clip to end: once this game ran the enemy again it stood in it for good
-- (Heisenberg's entrance, his change of form; bots 2026-12-23). So as we take it back, a move whose clip isn't the one playing is
-- over, and its AI picks the next. Pure.
function coop8_enemies_move_stale(ended, held, dead, want_bank, want_clip, bank, clip)
    if ended == true or held == true or dead == true or want_clip == nil or clip == nil then return false end
    return want_clip ~= clip or want_bank ~= bank
end
-- The same with its own clip playing, played out (the friend's lines had taken it there, or the layer was theirs as it began): the game
-- never marks that move as over. Only the move it was in as we took it back is watched. Pure -> "end", "wait" (at its end), nil
function coop8_enemies_move_over(ended, held, frame, last, since, now)
    if ended == true or held == true or not frame or not last or last < 1 or frame < last - 0.5 then return nil end
    return since and now - since > 1.0 and "end" or "wait"
end
-- Not at the very moment it is taken back: its AI, just switched on, never saw such an end, and it stood on with its move over (bots
-- 2026-12-23, twice of twice). Pure.
function coop8_enemies_move_grace(since, now) return now - since >= 0.5 end
-- A move ended here that is still there: the baby's walk (em1380) refuses a second walk after itself, and the game never ends a walk, only
-- replaces it. Its AI asked for the walk every frame and it stood on for good (bots 2026-12-30). Its actions start afresh then. Pure.
function coop8_enemies_move_refused(ended, held, dead, since, now)
    if since == nil or ended ~= true or held == true or dead == true or now < since then return nil end
    return now - since > 0.5 and "afresh" or "wait"
end
-- And an attack whose clip loops, taken back in the middle: it neither has the wrong clip nor comes to its end. Rose's last boss (em1900) hung
-- in her spirit balls with 1 health, her finale never came: nobody could go on (bots 2026-12-30). Still in that very attack (active, its own
-- timer, runs since before we took her) 10 s on, without having gone anywhere: over. Only she and Miranda (em1320), who has the same attacks:
-- others stand still for longer on purpose (the Executioner is under the ground for 30 s, the baby searches a room). Pure.
local LONG_WHO, LONG_WHAT, LONG_NOT = { "/em1900", "/em1320" }, { "Attack", "Shoot", "SpiritBall" }, { "Final", "Grapple", "Event", "Down", "Tower" }
local function has_one(name, words) for _, w in ipairs(words) do if name:find(w, 1, true) then return true end end return false end
function coop8_enemies_move_long(s)
    if s.ended or s.held or s.dead or s.idle or not s.active or not s.back then return false end
    if not has_one(s.id, LONG_WHO) or not has_one(s.name, LONG_WHAT) or has_one(s.name, LONG_NOT) then return false end
    return s.back > 10.0 and s.active >= s.back and (s.moved or 99) < 1.0
end
local function own_move(e)
    local a = e.up:call("get_actionUpdater")
    a = a and a:get_field("CurrentAction")
    local info = a and a:get_field("CurrentActionInfo")
    local mo = info and e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and mo:call("getLayer", 0)
    return l and a, info, l
end
E.own_move = own_move      -- (dev test t_hurt_rules: read from a real enemy)
local function end_move(e, a)
    a:call("set_isActionEnd", true)
    -- its plan starts afresh too: a "go there" goal asks for its walk once, as it begins, and waited for good on a walk that was ended
    -- (Heisenberg's way to his finale, the last hit by the player whose game had only his copy; bots 2026-12-23)
    -- (ThinkBase's own restart, the goals only: an enemy's also wipes the order and the state its story gave it, and he waited for those)
    local th = e.up:call("get_think")
    if th then sdk.find_type_definition("app.ThinkBase"):get_method("restart"):call(th) end
    E.move.stale = (E.move.stale or 0) + 1
    e.watch = { info = a:get_field("CurrentActionInfo"):get_address(), over = os.clock() }
    log("its own move here is over (" .. a:get_type_definition():get_full_name() .. "): " .. tostring(e.id))
end
local function end_stale_move(e)          -- (looked at by watch_move, half a second on)
    e.watch = nil
    local ok, err = pcall(function()
        local a, info = own_move(e)
        if a then e.watch = { info = info:get_address(), back = os.clock(), since = os.clock(), at = e.go:call("get_Transform"):call("get_Position"), gone = 0 } end
    end)
    if not ok and (not coop8_err_new or coop8_err_new("enemy move", err)) then log("its move: " .. tostring(err)) end
end
local function watch_move(id, e, now, dead)
    if dead or E.puppets[id] then e.watch = nil return end
    local w = e.watch
    if w.back and not coop8_enemies_move_grace(w.back, now) then return end
    local ok, err = pcall(function()
        local a, info, l = own_move(e)
        if not a or info:get_address() ~= w.info then e.watch = nil return end      -- (its next move: all well)
        if w.over then
            local act = coop8_enemies_move_refused(a:get_field("IsActionEnd"), l:call("get_Jacked"), e.dc:call("get_isDead"), w.over, now)
            if act ~= "wait" then e.watch = nil end
            if act == "afresh" then
                e.up:call("get_actionUpdater"):call("restart")
                log("it stood on in it, its actions start afresh: " .. tostring(id))
            end
            return
        end
        if w.back then
            w.back = nil
            local n = l:call("get_HighestWeightMotionNode")
            if n and coop8_enemies_move_stale(a:get_field("IsActionEnd"), l:call("get_Jacked"), e.dc:call("get_isDead"),
                info:get_field("MotionBankID"), info:get_field("MotionID"), n:call("get_MotionBankID"), n:call("get_MotionID")) then
                e.watch = nil end_move(e, a) return
            end
        end
        local act = coop8_enemies_move_over(a:get_field("IsActionEnd"), l:call("get_Jacked"), l:call("get_Frame"), l:call("get_EndFrame"), w.t, now)
        w.t = act == "wait" and (w.t or now) or nil
        if act == "end" then e.watch = nil end_move(e, a) return end
        local p = e.go:call("get_Transform"):call("get_Position")
        w.gone = math.max(w.gone, dist(p, w.at))
        if coop8_enemies_move_long({ id = tostring(e.id), name = a:get_type_definition():get_name(), active = a:get_field("ActiveTimer"), back = now - w.since, moved = w.gone,
            idle = a:call("get_isIdleAction"), held = l:call("get_Jacked"), dead = e.dc:call("get_isDead"), ended = a:get_field("IsActionEnd") }) then
            e.watch = nil end_move(e, a)
        end
    end)
    if not ok then e.watch = nil if not coop8_err_new or coop8_err_new("enemy move", err) then log("its move: " .. tostring(err)) end end
end

local function can_hit() return coop8_enemies_kill_now(coop8_in_play == nil or coop8_in_play() == true, player() ~= nil) end
kill_here = function(e, why)
    if not coop8_enemies_kill_ok(safe(e.dc.call, e.dc, "get_health"), stop_of(e)) then
        if not e.no_kill_said then e.no_kill_said = true log("not killed here, his fight isn't over (" .. tostring(why) .. "): " .. tostring(e.id)) end
        return
    end
    if not can_hit() then E.pending_kill[e.id] = true return false end
    if safe(e.dc.call, e.dc, "get_isDead") then return false end
    if e.kill_t and os.clock() - e.kill_t < 2 * KILL_LANDS then return false end      -- (one is landing: its lines say "dead" every time)
    -- his finale is over in the friend's game (see take_away). Killed here he was given back to himself, and the "finished" behind it left
    -- him alone as awake: he began his finale again (bots 2026-12-24, one full fight of two)
    if e.staged then
        E.pending_kill[e.id], E.spawn_applying[e.id] = nil, os.clock()
        take_away(e.go)
        return true
    end
    e.applying = os.clock()
    e.friend_kill_t = e.applying            -- (a death in the next APPLY_GUARD s is the friend's word: not sent back, see poll)
    allow_death(e)
    rescue_check(e)
    if coop8_enemies_kill_frees(E.puppets[e.id] ~= nil) then release(e.id, "the friend killed it: its own death plays here") end
    local hp = safe(e.dc.call, e.dc, "get_health") or 0
    e.kill_t = e.applying                   -- (looked at again a moment later: finish_kill)
    -- the game's own damage path, from our player, for more than it has left: it dies with its normal reaction
    local ok = coop8_enemies_hurt(e, player(), hp + 100000.0)
    log("killed here (" .. why .. "): " .. e.id .. " ok=" .. tostring(ok))
    E.applied = E.applied + 1
    return ok
end
E.kill_here = kill_here    -- (dev test t_enemy_gates)

-- Our player's doing on it (a hit, Rose's power): our claim, told to the others -> true when it was a copy and runs here from now
-- a boss: by its model, or by its health (Rose's have models of their own; the big lycans are fine with it too). Pure.
function coop8_enemies_is_boss(id, max)
    local em = tostring(id):match("/(em%d%d%d%d)[^/]*$")
    if em == "em1370" then return false end      -- (Angie: hides, no fight script to cut; her prompt is up only in the game that runs her)
    return STORY_MODELS[em or ""] == true or max ~= nil and max >= 8000
end
-- Angie's hide and seek (Chapter2_3, 1700): each game counts the stabs of its own player (app.Em1370.Em1370Core, 1 at the start, dead at 4),
-- so two players' stabs never added up (bots 2026-12-23). The count goes to the friend, and in the re-sync; it only ever goes up.
-- mine: ours, said: the friend's -> what ours becomes, or nil. Pure.
function coop8_enemies_stab_rule(mine, said)
    if not mine or not said or said < 1 or said > 4 or said <= mine then return nil end
    return said
end
local STABS = "<stabbedStatus>k__BackingField"
function E.stab_core(id, e)
    if not id:find("/em1370", 1, true) then return nil end
    if e.stab_core == nil then
        local th = safe(e.go.call, e.go, "getComponent(System.Type)", sdk.typeof("app.Em1370.Em1370Think"))
        e.stab_core = th and safe(th.get_field, th, "Core") or false
    end
    return e.stab_core or nil
end
function E.stab_look(id, e)
    local c = E.stab_core(id, e)
    local n = c and safe(c.get_field, c, STABS)
    if not n then return end
    if e.stabs and n > e.stabs then log("stabbed here, now at " .. n .. ": " .. id) coop8_send_event("estab " .. id .. " " .. n) end
    e.stabs = n
end
function E.stab_heard(id, said)
    local e = E.tracked and E.tracked[id]
    local c = e and E.stab_core(id, e)
    local n = c and coop8_enemies_stab_rule(safe(c.get_field, c, STABS), said)
    if not n then return end
    c:set_field(STABS, n) e.stabs = n
    log("stabbed by the friend, now at " .. n .. ": " .. id)
end
-- Rose's last boss (em1900): the hit that would kill her starts her finale in the game it lands in (fight phase 3: she beats Rose down, a
-- scene, then the attack Rose must answer with her power). The other game's own fight knows nothing of it: her going over in the middle
-- of it (nearer, shot, slowed) left one Rose lying there and the boss at 1 health in her ordinary moves (bots 2026-12-23). So from then
-- on she stays with the game it began in, which takes her if she was a copy there. Event: efinal <id>. Pure but for E.
--   -> "ours", "theirs" or nil; theirs: the friend (slot) who said so; both at once: the host's
function coop8_enemies_finale_side(ours, theirs, host)
    if ours and theirs then return host and "ours" or "theirs" end
    return ours and "ours" or theirs and "theirs" or nil
end
-- Whose word stands (review 2026-12-24). The first one's, while it is said again (every 5 s): a second game's own finale, begun by a stray
-- shot or by the scene in the middle of it, took her out of the first one's hands. FIN_QUIET s without it, another friend's word counts
-- (its game left); FIN_HOLD s without any, there is no finale (a new fight after a game over isn't the old one). Pure.
local FIN_QUIET, FIN_HOLD = 12.0, 30.0
function coop8_enemies_finale_heard(cur, cur_t, from, now)
    if cur ~= nil and cur ~= from and now - (cur_t or -100) < FIN_QUIET then return cur end
    return from
end
function coop8_enemies_finale_holds(t, now) return t ~= nil and now - t < FIN_HOLD end
-- for coop8_revive.lua: whose finale is on ("ours", "theirs", nil), and did our player fail to answer her last attack (called in the middle
-- of the game's update: nothing is searched, and a body that is gone isn't asked)
function E.finale_now()
    for _, e in pairs(E.tracked or {}) do
        local side = not e.dead and E.finale(e)
        if side and coop8_alive(e.go) then
            return side, side == "ours" and safe(function()
                local a = e.up:call("get_actionUpdater"):get_field("CurrentAction")
                return a:get_type_definition():get_name() == "FinalAttackCharge" and a:get_field("TriggerGameOver") end) == true, e.fin_theirs
        end
    end
    return nil, false
end
function E.finale(e) return coop8_enemies_finale_side(e.fin == true, e.fin_theirs, is_host()) end
-- Lady Dimitrescu's last form (em1230) is led by zones on the tower (Battle1: the stairs, 2: the walk round it, 4 and 5: the top), each
-- telling her in its own game what to do now. Run by the game of the player still on the stairs she stood waiting for them, and did nothing
-- to the one already up (bots 2026-12-24). So she is run where a player is furthest; level, the usual rules. "epart <id> <n>". Pure.
--   coop8_enemies_part_of(the hash of the part asked for last)    -> 1..5 or nil
--   coop8_enemies_part_side(ours, theirs, now, step)              -> "ours", "theirs" (and which friend: the furthest), nil: level or not known;
--                                                                   theirs: [slot] = { n, t, step }, good for FIN_HOLD s (said every 5 s);
--                                                                   level, the one where she broke the tower (step 2, below) is further
local PARTS = { [3773451456] = 1, [3695577510] = 2, [1975206308] = 3, [3467573824] = 4, [1970939011] = 5 }
function coop8_enemies_part_of(hash) return hash and PARTS[hash] or nil end
local function part_rank(n, step) return (n or 0) + ((step or 0) >= 2 and 0.5 or 0) end
function coop8_enemies_part_side(ours, theirs, now, step)
    local best, who = nil, nil
    for slot, t in pairs(theirs) do
        local r = part_rank(t.n, t.step)
        if now - t.t < FIN_HOLD and (not best or r > best or r == best and slot < who) then best, who = r, slot end
    end
    local mine = part_rank(ours, step)
    if not best or best == mine then return nil end
    if best > mine then return "theirs", who end
    return "ours"
end
-- a word from a friend further back than we are (theirs began again: a Restart, or their game's own start of her while ours was in a scene)
-- isn't taken over here: it would take her back too. Pure.
function coop8_enemies_part_behind(n, step, ours, our_step) return ours ~= nil and part_rank(n, step) < part_rank(ours, our_step) end
-- How far she is in a part goes over with her. Round the tower she has a count of her own (corridorHealth, 2000, twice), then she flies up and
-- breaks the tower; each next step lifts her health to what the rest of the fight needs (Em1230Core.setHealthLimit). Each game counted for
-- itself, so a change of sides put her back, and she was at 0 health before she ever broke the tower; there both games took her for dead,
-- which she can't be before the top (isEnableDie), and each fought its own from then on (bots 2026-12-24). So the game that runs her says
-- how far she is, the others keep the same, and from the flight on she doesn't change sides. Pure.
--   coop8_enemies_part_hit(mine, landing, hp, did, may_die)   where a friend's hit takes her (their hit off ours: her health may be lifted)
--   coop8_enemies_part_raise(mine, theirs, quiet)             her health in the game that runs her, taken over here or not (nil);
--                                                             quiet: s since our player hit her (that hit may not be in their word yet)
--   coop8_enemies_part_keeps(step)                            does she stay where she is run now
function coop8_enemies_part_hit(mine, landing, hp, did, may_die)
    local base = landing and math.min(mine, landing) or mine
    local to = did and base - did or hp
    if not did and to >= base - 0.5 then return nil end
    return math.max(to, may_die and 0 or 1)
end
function coop8_enemies_part_raise(mine, theirs, quiet)
    if math.abs(theirs - mine) < 0.5 or quiet < 2.0 and theirs < mine + 1000 then return nil end
    return theirs
end
function coop8_enemies_part_keeps(step) return step ~= nil and step >= 2 end
function E.part_status(e)
    return e.part and safe(function() return e.up:call("get_characterCore"):get_field("cachedIEm1230Status") end)
end
function E.part_may_die(e)
    local st = E.part_status(e)
    return st == nil or safe(st.call, st, "get_isEnableDie") ~= false
end
-- from the game that runs her: her step here is the same
function E.part_heard(id, e, n, step, count, hp, may_die)
    local pp = E.puppets[id]
    local st = pp and pp.e == e and not e.dead and E.part_status(e)
    if not st or not validate(os.clock()) then return end
    local was = safe(st.call, st, "get_corridorMainFlowNo")
    if coop8_enemies_part_behind(n, step, e.part, was) then return end
    if may_die and not E.part_may_die(e) then st:call("set_isEnableDie", true) end      -- (else our player's last hit never counts here)
    st:call("set_corridorMainFlowNo", step)
    st:call("set_corridorHealth", count + 0.0)
    if was ~= step then log("her step " .. step .. " there (" .. tostring(was) .. " here): " .. id) end
    local mine, mx = safe(e.dc.call, e.dc, "get_health"), safe(e.dc.call, e.dc, "get_maxHealth")
    -- (a hit of ours no look has seen yet: not healed away before it is told)
    local ours = coop8_enemies_attacked(e, our_attack_t, os.clock())
    local to = mine and mx and not e.target and not ours and hp >= 1 and coop8_enemies_part_raise(mine, hp, os.clock() - (e.part_hit_t or -100))
    if to then
        e.dc:call("setHealth(System.Single, System.Single)", to + 0.0, mx + 0.0)
        e.hp = to
    end
end
function E.part_word(id, e)
    local st = not E.puppets[id] and E.part_status(e)
    local step = st and safe(st.call, st, "get_corridorMainFlowNo")
    if not step then return "epart " .. id .. " " .. e.part, nil end
    return string.format("epart %s %d %d %.1f %.1f %d", id, e.part, step, safe(st.call, st, "get_corridorHealth") or 0,
        safe(e.dc.call, e.dc, "get_health") or 0, safe(st.call, st, "get_isEnableDie") == true and 1 or 0), step
end
function E.side(e)             -- whose game she is bound to: Rose's last boss' finale, or how far up the tower
    local side = E.finale(e)
    if side or not (e.part or e.part_theirs) then return side, side == "theirs" and e.fin_theirs or nil end
    local st = E.part_status(e)
    return coop8_enemies_part_side(e.part, e.part_theirs or {}, os.clock(), st and safe(st.call, st, "get_corridorMainFlowNo"))
end
function E.pin_look(id, e, why)
    local side, who = E.side(e)
    if many() then
        if is_host() and (side or E.asg[id]) then
            E.asg[id] = E.asg[id] or {}
            E.asg[id].pin = side == "ours" and 0 or side == "theirs" and who or nil
        end
    elseif side == "ours" and E.puppets[id] and E.puppets[id].e == e then release(id, why) end
end
function E.part_look(id, e)
    if not id:find("/em1230", 1, true) or e.dead then return end
    local now = os.clock()
    local n = coop8_enemies_part_of(safe(function()
        return e.up:call("get_characterCore"):get_field("cachedIEm1230Status"):call("get_zoneRequestedThinkOrderHash") end))
    if n and n ~= e.part then
        log("her part " .. n .. " here (" .. tostring(e.part) .. " before): " .. id)
        e.part, e.part_t = n, nil
    end
    if e.part and not E.over_here() then
        local word, step = E.part_word(id, e)
        if step ~= e.part_step or now - (e.part_t or -100) > (step and 1.0 or 5.0) then
            e.part_t, e.part_step = now, step
            if coop8_send_event then coop8_send_event(word) end
        end
    end
    E.pin_look(id, e, "our player is further with her")
end
-- our player's real death is under way (the game over screen, till the Restart): this fight is over, and what is said of it would be
-- taken for the new one by a friend who is back already
function E.over_here() return coop8_revive ~= nil and coop8_revive.allow_death == true end
function E.final_look(id, e)
    if not id:find("/em1900", 1, true) or e.dead then return end
    if e.fin_theirs and not coop8_enemies_finale_holds(e.fin_theirs_t, os.clock()) then
        e.fin_theirs = nil
        log("her finale in the friend's game: not heard of any more: " .. id)
    end
    if not e.fin and not e.fin_theirs and safe(function()
        return e.up:call("get_characterCore"):get_field("MyStatus"):get_field("<battleCondition>k__BackingField"):get_field("<phase>k__BackingField") end) == 3 then
        e.fin = true
        log("her finale begins here: " .. id)
    end
    -- (said again now and then: one word lost, or a game that joined or loaded in the middle of it, and she'd go over)
    if e.fin and os.clock() - (e.fin_t or -100) > 5.0 and not E.over_here() then
        e.fin_t = os.clock()
        if coop8_send_event then coop8_send_event("efinal " .. id) end
    end
    E.pin_look(id, e, "her finale began here")
end
local function may_change(id, e, now)
    if E.side(e) then return false end
    local st = E.part_status(e)
    if st and coop8_enemies_part_keeps(safe(st.call, st, "get_corridorMainFlowNo")) then return false end
    if e.boss == nil then e.boss = coop8_enemies_is_boss(id, safe(e.dc.call, e.dc, "get_maxHealth")) end
    if not e.staged and not e.boss then return true end
    e.side_t = e.side_t or now
    if not e.staged then return coop8_enemies_may_change(false, nil, nil, now - e.side_t, true) end
    return coop8_enemies_may_change(true, e.target or safe(e.dc.call, e.dc, "get_health"), stop_of(e), now - e.side_t)
end
E.may_change = may_change
local function take_for_us(id, e, now, why, power)
    local pp = E.puppets[id]
    if pp and (not power or E.side(e)) and not may_change(id, e, now) then return false end
    local held = pp and pp.e == e and pp.ep_buf ~= nil
    local can_send = not coop8_join_allows or coop8_join_allows("eaggro ")
    if not can_send or held or not coop8_enemies_aggro_may_claim(E.aggro[id], now) then return false end
    local na, send = coop8_enemies_aggro_claim(E.aggro[id], now)
    E.aggro[id] = na
    if send and coop8_send_event then coop8_send_event("eaggro " .. id) E.sent = E.sent + 1 end
    if many() then                 -- (a request: the host says who runs it, own_pass gives it back to us)
        e.hit_t = now
        if is_host() then E.claim(id, 0, now) end
    elseif pp and pp.e == e then
        release(id, why)
        return true
    end
    return false
end
-- Rose's power (2026-12-22, bots): it slows an enemy by the marker on that enemy's body here (app.Pl3000SlowMarker: SlowRate 0.2
-- of its speed for some seconds), so on one the friend's game runs it did nothing: that game never heard of it and the enemy
-- came on at full speed in both. Now it claims the enemy as a hit does, for as long as it lasts, and our game runs it slowed.
-- The marker only ever tells of our own player's power: the friend's Rose is a body with no power here. Pure:
--   coop8_enemies_power_on(rate)   is our power on it
function coop8_enemies_power_on(rate) return type(rate) == "number" and rate < 0.99 end
local MARKER = sdk.find_type_definition("app.Pl3000SlowMarker") and sdk.typeof("app.Pl3000SlowMarker")
local function power_look(id, e, now)
    if e.marker == nil then e.marker = safe(e.go.call, e.go, "getComponent(System.Type)", MARKER) or false end
    if e.marker and coop8_enemies_power_on(safe(e.marker.call, e.marker, "get_SlowRate")) then
        take_for_us(id, e, now, "Rose's power is on it: it runs here", not e.staged)
    end
end

local poll_t = 0
local function poll(now)
    if now - poll_t < POLL_EVERY then return end
    poll_t = now
    tell_down()
    -- (a friend's hit that waited in vain for another friend's word)
    if #E.order.q > 0 then
        coop8_enemies_wait(E.order, now, function(w)
            local was = coop8_use and coop8_use(w.from)
            local ok, err = pcall(E.land_hit, w)
            if was then coop8_use(was) end
            if not ok then log("a hit that waited: " .. tostring(err)) end
        end)
    end
    local rose = MARKER and coop8_rose_here ~= nil and coop8_rose_here() == true
    local look_t = E.look_t or now
    E.look_t = now
    local menu = nil                                   -- (the bag or the pause menu open: the enemies stand still)
    local function stopped()
        if menu == nil then
            local gm = sdk.get_managed_singleton("app.GUIManager")
            menu = gm ~= nil and safe(gm.call, gm, "isExclusiveMode") == true
        end
        return menu
    end
    for id, e in pairs(E.tracked) do
        local hp = safe(e.dc.call, e.dc, "get_health")
        local dead = safe(e.dc.call, e.dc, "get_isDead") == true
        if dead and e.part and not e.dead and not e.kill_t and not (e.friend_kill_t and now - e.friend_kill_t < APPLY_GUARD) and not E.part_may_die(e) then
            local mx = safe(e.dc.call, e.dc, "get_maxHealth")      -- (see coop8_enemies_part_hit: she has steps to go)
            if mx and pcall(e.dc.call, e.dc, "setHealth(System.Single, System.Single)", 1.0, mx + 0.0) then hp, dead = 1, false end
        end
        if (e.kill_t or e.put_t or e.target) and stopped() then coop8_enemies_hold_times(e, now - look_t) end
        if e.kill_t then
            finish_kill(e, dead, now)
            hp, dead = safe(e.dc.call, e.dc, "get_health"), safe(e.dc.call, e.dc, "get_isDead") == true
        end
        -- The friend's damage being applied (e.target, its value) lands on the enemy's next update; half a second on it
        -- is raised to that value if it landed weaker here, never lowered back: below it is our own player's damage
        -- meanwhile (or the friend's landing stronger here) and goes to the friend as ours, below (review 2026-12-01:
        -- healed back to the friend's value, a hit of ours in that time was lost, and for APPLY_GUARD s our player's
        -- damage wasn't sent - with both shooting one lycan, hits went missing and the second shooter never counted).
        -- (our player attacked since the friend's damage began landing; with none landing, in the last 0.5 s)
        local attacked = coop8_enemies_attacked(e, our_attack_t, now)
        if attacked and e.part then e.part_hit_t = now end
        if e.put_t and now - e.put_t > 0.4 then
            if coop8_enemies_hit_stuck(e.dc:get_field("ManualDamageInfo") ~= nil, e.put_t, now) then
                e.dc:set_field("ManualDamageInfo", nil)
                log("damage put on it was stuck, taken off: " .. id)
            end
            e.put_t = nil
        end
        -- (a hit of ours took him to his stop while the friend's was on its way in: not past it)
        if e.floor and hp and not dead and hp < e.floor - 0.5 then
            local mx = safe(e.dc.call, e.dc, "get_maxHealth")
            if mx then pcall(e.dc.call, e.dc, "setHealth(System.Single, System.Single)", e.floor + 0.0, mx + 0.0) hp = e.floor end
        end
        if e.target and now - e.target_t > 0.5 then
            e.floor = nil
            if hp and not dead and (hp > e.target + 0.5 or (hp < e.target - 0.5 and not attacked)) then
                local mx = safe(e.dc.call, e.dc, "get_maxHealth")
                local o = e.target < 1 and order_of(e)
                local to = coop8_enemies_set_to(e.target, o and safe(o.call, o, "get_hasForbidDieRequest") == true)
                if mx and hp ~= to then pcall(e.dc.call, e.dc, "setHealth(System.Single, System.Single)", to + 0.0, mx + 0.0) hp = to end
                e.target = to
            end
            e.hp, e.target = math.min(e.hp or e.target, e.target), nil
        end
        local known = e.target or e.hp              -- the friend's game's value (or the one it is getting)
        -- (see the aggro hit below: its own AI back, it is hit again, by 1, from our player)
        if e.provoke_t and now >= e.provoke_t and can_hit() then
            e.provoke_t = nil
            if not dead and not E.puppets[id] then
                coop8_enemies_hurt(e, player(), 1.0)
                E.move.provoked = (E.move.provoked or 0) + 1
            end
        end
        -- a kill the friend sent while this game couldn't look (E.pending_kill), for an enemy already known here
        if E.pending_kill[id] and not dead and not e.dead then
            E.pending_kill[id] = nil
            kill_here(e, "the friend killed it (remembered)")
        end
        if dead and not e.dead then
            e.dead, e.dead_t = true, now
            -- every death here but one the friend's own "ekill" made is sent (review 2026-12-01: one within APPLY_GUARD
            -- of the friend's damage wasn't - our player could still land the kill there, and the friend's enemy lived
            -- on while ours lay dead); a kill the friend already has comes back to kill_here, which stops at a dead one
            local by_friend = e.friend_kill_t and now - e.friend_kill_t < APPLY_GUARD
            if not by_friend and coop8_send_event then
                local function tell() coop8_send_event("ekill " .. id) end
                if attacked and coop8_join_our_hit then coop8_join_our_hit(tell) else tell() end
                E.mine[id] = true E.sent = E.sent + 1
            end
            if coop8_enemy_died then pcall(coop8_enemy_died, id, by_friend == true) end      -- (coop8_results.lua)
        elseif hp and known and (hp < known - 0.5 or e.own_hit) and not dead and (attacked or not e.target) then
            e.own_hit = nil
            -- our player hurt it: it goes for our player (aggro, see AGGRO_S) - our game runs it, the friend's follows.
            -- Not a copy held by an event (a grab of the friend's: its pose comes from the friend's game, which can't
            -- give it up mid-grab - review 2026-12-01, bots: the grab torn apart under A), and not while this game may
            -- not send it (joining: the friend would never hear)
            if attacked and take_for_us(id, e, now, "our player hurt it: it goes for us") then
                -- the hit landed while its AI was off here, so the AI never took it as one: a 1-point one from our
                -- player once its AI is back (a moment later) turns it on our player (bot B 2026-12-01: given back,
                -- it stood where it was, 17 m off)
                e.provoke_t = now + 0.15
            end
            if now - e.sent_t >= HP_SEND_EVERY then tell_hit(id, e, hp, now, attacked) end      -- (else the next look sends it: still below)
        elseif hp and e.hp and hp > e.hp and not e.target then e.hp = hp       -- healed / reset (not while the friend's lands)
        end
        if rose and not dead then power_look(id, e, now) end
        if e.staged ~= false then form_look(id, e, now, dead) end
        if e.watch then watch_move(id, e, now, dead) end
        grab_look(id, e, now)
    end
end

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_enemies_gen ~= GEN then return nil end
    -- the SAFETY RULE: the re-sync can come at any moment (a hello, a load), so the enemies are confirmed here first
    -- (review 2026-11-29: it read health from enemies a story step may just have destroyed)
    local down = coop8_revive ~= nil and coop8_revive.downed == true
    if not validate(os.clock()) then return down and { "erank " .. coop8_enemy_rank, "edown 1" } or { "erank " .. coop8_enemy_rank } end
    local out = { "erank " .. coop8_enemy_rank }
    if down then out[#out + 1] = "edown 1" end
    if E.over_here() then return out end
    -- damaged enemies' health too (2026-11-29: damage done before the friend connected stayed missing in their game,
    -- 700 there against 640 here); "ehp" only ever lowers health on the other side
    for id, e in pairs(E.tracked or {}) do
        local hp = not e.dead and e.dc and safe(e.dc.call, e.dc, "get_health")
        local mx = hp and safe(e.dc.call, e.dc, "get_maxHealth")
        if hp and mx and hp < mx - 0.5 and hp > 0 then
            if many() then out[#out + 1] = coop8_enemies_word(E.order, id, false) end
            out[#out + 1] = string.format("ehp %s %.1f", id, hp)
        end
        if not e.dead and (e.stabs or 1) > 1 then out[#out + 1] = "estab " .. id .. " " .. e.stabs end
        if not e.dead and e.fin then out[#out + 1] = "efinal " .. id end
        if not e.dead and e.part then out[#out + 1] = (E.part_word(id, e)) end
        -- and the ones we saw die (an "ekill" lost or not applied there; review 2026-12-01)
        if e.dead and e.dead_t then out[#out + 1] = "ekill " .. id E.mine[id] = true end
    end
    for id, l in pairs(E.live or {}) do
        if safe(l.info.call, l.info, "get_isCompleted") == true then
            if not coop8_enemies_scene_actor(id) then out[#out + 1] = "edone " .. id E.mine[id] = true end
        elseif E.is_out(id, l) then out[#out + 1] = ((is_host() or not E.one_body(id)) and "espawn " or "ebody ") .. id end    -- (one body: where the host's is)
    end
    if many() and is_host() then for id in pairs(E.asg) do out[#out + 1] = E.own_word(id) end end
    return out
end

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_enemies_gen ~= GEN then return end
    local oid, who = text:match("^eown (%S+) (%S+)$")
    if oid then if not is_host() then E.own[oid] = who end return end
    -- (with more than one friend the party's world is the host's: another guest's restart takes back nothing here)
    if text:find("^eworld ") then      -- (a load, a new game or a Restart: how far they were with her, or that her finale was theirs, was of their old world)
        for _, e in pairs(E.tracked or {}) do
            if e.part_theirs then e.part_theirs[from or 1] = { n = 0, t = os.clock() } end
            if e.fin_theirs == (from or 1) then e.fin_theirs = nil end
        end
    end
    if many() and (is_host() or (from or 1) ~= 1) and (text:find("^eworld ") or text:find("^eundo ")) then return end      -- (a guest's first friend is the host)
    local rk = text:match("^erank (%d+)$")
    if rk then
        local was_host = is_host()
        E.friend_rank = tonumber(rk)
        if E.friend_rank == coop8_enemy_rank then        -- same number (rare): draw again and tell the friend
            coop8_enemy_rank = math.random(1, 1073741823)
            if coop8_send_event then coop8_send_event("erank " .. coop8_enemy_rank) end
        elseif not E.rank_sent_back then                  -- make sure the friend has ours too
            E.rank_sent_back = true
            if coop8_send_event then coop8_send_event("erank " .. coop8_enemy_rank) end
        end
        if was_host ~= is_host() then log("tie host for enemies: " .. (is_host() and "this game" or "the friend's game")) end
        return
    end
    local wk = text:match("^eworld (%S+)$")
    if wk then                                     -- the friend's world restarted (see tell_world_restart)
        if wk ~= "retry" then forget_world("theirs") end
        -- A Restart takes its world back to its last checkpoint, where its kills and finishes from before it stand: the
        -- ones waiting here for an enemy to come out are kept, and those its Restart undid come back one by one
        -- ("eundo"). Its finished points are forgotten all the same (their one use, putting back a lycan of ours for a
        -- waiting spawn, is what took a live one away; forgotten, a spawn may only wait longer).
        local ts = { E.friend_done, E.pending_done, E.done_copy, E.pending_kill, E.pending_spawn, E.spawn_retry, E.gave_up }
        if wk == "retry" then ts = { E.friend_done, E.pending_spawn, E.spawn_retry, E.gave_up } end
        local n = 0
        for _, t in ipairs(ts) do
            for k in pairs(t) do t[k] = nil n = n + 1 end
        end
        log("the friend's world restarted (" .. wk .. "): " .. n .. " marks of its old world forgotten"
            .. (wk == "retry" and " (its kills and finishes waiting here kept: the ones its Restart undid come back)" or ""))
        return
    end
    local uid = text:match("^eundo (%S+)$")
    if uid then                                    -- the friend's Restart brought this one back (see recheck_ours)
        local had = E.pending_kill[uid] or E.pending_done[uid] or E.friend_done[uid]
        E.friend_done[uid], E.pending_done[uid], E.pending_kill[uid], E.done_copy[uid] = nil, nil, nil, nil
        log("the friend's Restart brought back " .. uid .. (had and ": its kill / finish forgotten here" or " (nothing of it kept here)"))
        return
    end
    local sid, ask = text:match("^espawn (%S+)$"), text:match("^ebody (%S+)$")
    if ask then
        local there = false
        for hid, h in pairs(E.live or {}) do
            local e = E.tracked[hid]
            if E.model_of(hid) == E.model_of(ask) and h.inst ~= nil and not (e and e.dead) then there = true end
        end
        if not coop8_enemies_body_ask(is_host(), E.one_body(ask), there) then return end
        sid = ask
    end
    if sid then
        E.unseen[sid] = nil                       -- (out anew: old lines say nothing of this one)
        local t = os.clock()
        local one = E.one_body(sid)
        if not coop8_enemies_word_rule(one, many(), is_host(), from == 1) then return end
        if coop8_enemies_body_relay(one, many(), is_host(), E.live ~= nil and E.live[sid] ~= nil) and coop8_send_event then coop8_send_event("espawn " .. sid) end
        if one and not (is_host() and (E.left[E.model_of(sid)] or {})[sid]) then E.one_place(sid, E.model_of(sid)) end
        if validate(t) and E.live and E.live[sid] and coop8_enemies_spawn_now(coop8_settled == nil or coop8_settled() == true, E.spawn_t, t) then
            spawn_here(sid, E.live[sid], "the friend's game brought it out")
        else E.pending_spawn[sid] = t end
        return
    end
    local did = text:match("^edone (%S+)$")
    if did and coop8_enemies_scene_actor(did) then return end      -- each game's scene runs its own actors
    if did then
        local now = os.clock()
        E.spawn_retry[did], E.gave_up[did], E.pending_spawn[did] = nil, nil, nil      -- finished in the friend's game: no more asking for it here
        E.friend_done[did] = true
        -- (while loading or in a scene here it waits, like one not out yet: poll_presence looks at it, and at whose actor it is)
        local act = coop8_enemies_done_now(coop8_settled == nil or coop8_settled(now) == true, coop8_event_running ~= nil and coop8_event_running(now) == true, E.out_in_scene[did] == true)
        if not (act == "apply" and validate(now) and E.live and E.live[did] and done_here(did, E.live[did], "the friend's game finished it")) then
            E.pending_done[did] = now
        end
        return
    end
    local st_id, st_n = text:match("^estab (%S+) (%d)$")
    if st_id then if validate(os.clock()) then E.stab_heard(st_id, tonumber(st_n)) end return end
    local part_id, part_n, part_more = text:match("^epart (%S+) (%d)(.*)$")
    if part_id then
        local e = E.tracked and E.tracked[part_id]
        local step, count, hp, die = part_more:match("^ (-?%d+) (-?[%d%.]+) (-?[%d%.]+) ?(%d?)$")
        if e then e.part_theirs = e.part_theirs or {} e.part_theirs[from or 1] = { n = tonumber(part_n), t = os.clock(), step = tonumber(step) } end
        local pp = e and step and E.puppets[part_id]
        if pp and (pp.from or 1) == (from or 1) then E.part_heard(part_id, e, tonumber(part_n), math.floor(tonumber(step)), tonumber(count), tonumber(hp), die == "1") end
        return
    end
    local fin_id = text:match("^efinal (%S+)$")
    if fin_id then
        local e = E.tracked and E.tracked[fin_id]
        if e then
            local now = os.clock()
            local whose = coop8_enemies_finale_heard(e.fin_theirs, e.fin_theirs_t, from or 1, now)
            if whose ~= e.fin_theirs then log("her finale began in the friend's game: " .. fin_id) end
            if whose == (from or 1) then e.fin_theirs, e.fin_theirs_t = whose, now end
        end
        return
    end
    local dn = text:match("^edown ([01])$")
    if dn then                                     -- the friend went down / is up again (see coop8_enemies_down_rule)
        E.friend_down_t = dn == "1" and os.clock() or nil
        log("the friend is " .. (dn == "1" and "down: their enemies are ours while we stand" or "up: the usual rules again"))
        return
    end
    local aid = text:match("^eaggro (%S+)$")
    if aid and many() then if is_host() then E.claim(aid, from or 1, os.clock()) end return end
    if aid then                                    -- the friend's player hurt it: the friend's game runs it now
        local now = os.clock()
        local a = E.aggro[aid]
        if coop8_enemies_aggro_accept(a, now, is_host()) then E.aggro[aid] = { mine = false, t = now }
        elseif coop8_send_event then
            -- ours holds (two claims at once, we host): the friend gave its copy back on its claim, so it hears ours
            -- and follows (review 2026-12-01: turned down without a word, both games ran it)
            a.sent = now
            coop8_send_event("eaggro " .. aid)
        end
        return
    end
    local hurt_id = text:match("^ehp (%S+)")
    local hurt = hurt_id and E.tracked and E.tracked[hurt_id]
    if coop8_enemies_hear(E.order, text, from, os.clock(), E.land_hit, hurt ~= nil and hurt.part ~= nil and hurt.part ~= false) then return end
    local id = text:match("^ekill (%S+)$")
    if not id then return end
    if not validate(os.clock()) then E.pending_kill[id] = true return end       -- can't look now: the kill is applied when the enemy is seen
    local e = E.tracked[id]
    if e and e.part then e.friend_kill_t = os.clock() end      -- (at 0 here already, not looked at yet: poll would put her back to 1)
    if e then kill_here(e, "the friend killed it") else E.pending_kill[id] = true log("remembered kill: " .. id) end
end
-- a friend's hit, when its turn has come (coop8_enemies_hear). did 0: we have it already
function E.land_hit(w)
    if not validate(os.clock()) then return end
    local hid, hp, did = w.id, w.hp, w.did
    local e = E.tracked[hid]
    if e and hp and not e.dead and not e.kill_t and can_hit() then      -- (kill_t: a kill is landing, a hit that waited must not take its place)
        local mine, mx = safe(e.dc.call, e.dc, "get_health"), safe(e.dc.call, e.dc, "get_maxHealth")
        -- (a hit of ours no look has seen yet is told first: behind the friend's value it would never be)
        local now = os.clock()
        if mine and coop8_enemies_attacked(e, our_attack_t, now) and safe(e.dc.call, e.dc, "get_isDead") ~= true then
            local was = e.target or e.hp
            tell_hit(hid, e, mine, now, true)
            if was and mine < was - 0.5 then e.own_hit = true end       -- (poll: it goes for our player)
        end
        local to
        if mine and mx and e.part then to = coop8_enemies_part_hit(mine, e.target, hp, did, E.part_may_die(e))
        else to = mine and mx and coop8_enemies_land(mine, e.target, hp, did) end
        local stop = to and stop_of(e)
        to = to and coop8_enemies_stop_at(mine, to, hp, stop)
        if to then
            hp = to
            e.applying = os.clock()
            e.hp = hp
            -- the game's own damage path (the enemy flinches). It lands on the enemy's next update, not at once
            -- (bot test 2026-11-27), so the exact value is checked half a second later (see poll).
            coop8_enemies_hurt(e, player(), (e.part and did or mine - hp) + 0.0)
            e.target, e.target_t = hp, os.clock()
            e.floor = stop and mine > stop and stop or nil
            E.applied = E.applied + 1
            rescue_check(e)
        end
    end
end

-- Movement (Molded Together's "host and puppets", per enemy) ---------------------------------------------------
-- The game that runs an enemy (its real AI) sends one snapshot line for it while it is out in the world. The other
-- game makes its copy a puppet: its AI is switched off (requestThinkOff) and it is put where the line says,
-- playing the same clip. Who runs it: the game whose player is nearer (by OWN_MARGIN or more, so it doesn't flip
-- back and forth). Only an enemy that our own game has out in the world is followed, and never while a scene runs
-- here (the scene moves its own actors). A puppet that gets no line for PUPPET_TIMEOUT gets its AI back.
-- Deaths (2026-12-01): a copy dies with its AI off, and the game's death (Em1240Core.onDie -> its dead action) never
-- starts on it - bot B: a copy our player killed stood on its last clip (hip 1.02 m above its feet) while the real one
-- lay down in the friend's game (0.27 m). A lycan's death is clips on layer 0 (bank 1200: 1200/5200, 1200/2050...),
-- whose own events lay the body down. So the runner keeps sending a dead enemy's lines for DEATH_LINES_S (until its
-- game takes the body away: a lycan's after about 2 s), and a copy that dies - by our hand or the friend's ("ekill") -
-- stays a copy while they come, playing them; its AI is given back once they stop.
local DEATH_LINES_S = 8.0
local change_motion
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then change_motion = m end
end
local function layer0(go)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    return m and safe(m.call, m, "getLayer", 0)
end
E.layer0 = layer0

-- Extra layers (2026-11-29, "enemy animations need mapping"): an enemy plays more than layer 0 - a lycan: roars and
-- head on layer 3 (bank 1500), face on layer 5 (bank 1300), bot B. The runner adds each active one to its line as
-- "L<layer>:<bank>:<clip>:<frame>:<blend>:<joint mask>:<blend mode>" (older versions read only the first 12 numbers
-- and ignore these; v0.5.4 and before send none of the last three); the follower plays them on the same layers, like
-- layer 0, on the runner's frame, at its blend, with its joint mask and blend mode (a roar is additive).
-- A layer the runner's lines leave out for XL_RELEASE s is over there (its blend went under 0.05) and is let go here
-- (2026-12-01; owner: after a grab the lycan "would slide some times tposing in the ground": bot B's copies held
-- layer 3 on a roar's last frame (1500/50, 260/260) at full blend for good - the roar ends crouched, the hip at the
-- root, 0.9 m low - long after the runner's roar; blend 0 put them back up, and a copy taken over kept the layer
-- under its own AI and sent it back to the other game).
local XL_MAX = 6
local XL_RELEASE = 0.2
local function extra_layers(go)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local n = m and safe(m.call, m, "getLayerCount") or 0
    local out, k = {}, 0
    for i = 1, math.min(n, 8) - 1 do
        local l = safe(m.call, m, "getLayer", i)
        local id = l and safe(l.call, l, "get_MotionID")
        local br = l and safe(l.call, l, "get_BlendRate") or 0
        if id and id < 4294967295 and br > 0.05 and k < XL_MAX then
            k = k + 1
            out[#out + 1] = string.format(" L%d:%d:%d:%.1f:%.2f:%d:%d", i, safe(l.call, l, "get_MotionBankID") or 0, id, safe(l.call, l, "get_Frame") or 0, br,
                safe(l.call, l, "get_JointMaskID") or 0, safe(l.call, l, "get_BlendMode") or 0)
        end
    end
    return table.concat(out)
end
-- the extra layers a line of the runner's names: kept as the newest of each, and when it was last named
local function note_layers(pp, xl, now)
    if not xl then return end
    pp.xl_last, pp.xl_seen = pp.xl_last or {}, pp.xl_seen or {}
    for li, x in pairs(xl) do pp.xl_last[li], pp.xl_seen[li] = x, now end
end
-- (an enemy confirmed this frame) the runner's extra layers on our copy, at its blend; one its lines left out for
-- XL_RELEASE s is let go. And nothing else: a layer of our copy playing a clip the runner's lines don't name goes to
-- blend 0 (looked for every XL_SCAN s) - this game plays some on a copy by itself, its AI off (bot B 2026-12-01: a
-- copy roared on layer 3, 1500/50 over and over, while the runner's lycan was quiet), and they ended the same way.
local XL_SCAN = 0.1
local function play_extra_layers(pp, go, now)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if not m then return end
    pp.xl_t = pp.xl_t or {}
    if now - (pp.xl_scan_t or -100) >= XL_SCAN then
        pp.xl_scan_t = now
        for li = 1, math.min(safe(m.call, m, "getLayerCount") or 0, 8) - 1 do
            if not (pp.xl_last and pp.xl_last[li]) then
                local l = safe(m.call, m, "getLayer", li)
                local mid = l and safe(l.call, l, "get_MotionID")
                if mid and mid < 4294967295 and (safe(l.call, l, "get_BlendRate") or 0) > 0.05 then
                    pcall(l.call, l, "set_BlendRate", 0.0)
                    pp.xl_foreign = pp.xl_foreign or {}
                    pp.xl_foreign[li] = true
                end
            end
        end
    end
    -- (a layer found playing on its own is kept at 0 every frame: this game ramps its blend up again)
    for li in pairs(pp.xl_foreign or {}) do
        if pp.xl_last and pp.xl_last[li] then pp.xl_foreign[li] = nil
        else
            local l = safe(m.call, m, "getLayer", li)
            if l and (safe(l.call, l, "get_BlendRate") or 0) > 0.05 then pcall(l.call, l, "set_BlendRate", 0.0) end
        end
    end
    for li, x in pairs(pp.xl_last or {}) do
        local l = safe(m.call, m, "getLayer", li)
        if l then
            if now - (pp.xl_seen[li] or -100) > XL_RELEASE then
                pcall(l.call, l, "set_BlendRate", 0.0)
                pp.xl_last[li], pp.xl_seen[li], pp.xl_t[li] = nil, nil, nil
            else
                local bank, mid = safe(l.call, l, "get_MotionBankID"), safe(l.call, l, "get_MotionID")
                if bank ~= x[1] or mid ~= x[2] then
                    local key = x[1] * 100000 + x[2]
                    local last = pp.xl_t[li]
                    if not last or last.key ~= key or now - last.t > 1.0 then
                        pp.xl_t[li] = { key = key, t = now }
                        pcall(change_motion.call, change_motion, l, math.floor(x[1]), math.floor(x[2]), x[3] + 0.0, 6.0, 2, 0)
                    end
                else
                    -- the same clip: on the runner's frame (it starts a roar again on the same clip; ours stayed on
                    -- the last frame)
                    local fr = safe(l.call, l, "get_Frame")
                    if fr and math.abs(fr - x[3]) > 20 then pcall(l.call, l, "set_Frame", x[3] + 0.0) end
                end
                pcall(l.call, l, "set_BlendRate", x[4] or 1.0)
                -- the runner's joint mask: a lycan's roar is upper body only (mask 7); left at 0 on our copy it took
                -- the hips with it (ToThirdHouse at -0.02 m against 0.82, bot B 2026-12-01)
                if x[5] and safe(l.call, l, "get_JointMaskID") ~= x[5] then pcall(l.call, l, "set_JointMaskID", x[5]) end
                -- and its blend mode: a lycan's roar is additive (1) over the body's clip; played as an override (0)
                -- on our copy the jaw and the hips took the roar's own values ("their jaw gets stretched back")
                if x[6] and safe(l.call, l, "get_BlendMode") ~= x[6] then pcall(l.call, l, "set_BlendMode", x[6]) end
            end
        end
    end
end
-- (an enemy confirmed this frame) every extra layer we played on our copy let go, before its own AI has it back
local function let_go_layers(pp, go)
    local m = pp.xl_last and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if m then
        for li in pairs(pp.xl_last) do
            local l = safe(m.call, m, "getLayer", li)
            if l then pcall(l.call, l, "set_BlendRate", 0.0) end
        end
    end
    pp.xl_last, pp.xl_seen = nil, nil
end
-- A copy's MoveController, while it is one (see coop8_enemies_line_at): its clip doesn't move it (root motion scales
-- 0), and it isn't pushed out of what it overlaps (_IsAdjust / _IsSubAdjust off: bot B 2026-12-01, copies drawn up
-- to 1.9 m from where we put them, a frame or two at a time - WallBreak out of the barn wall it had broken in the
-- friend's game, 72 times in 30 s, the others out of the friend's body as they lunged at it; with adjust off, 0.03 m
-- at worst). The friend's game already kept the real ones apart; our own player is still pushed off a copy by its own
-- adjust. Fields only, read and written as fields.
local COPY_MC = { { "RootPositionScale", 0.0, 1.0 }, { "RootRotationScale", 0.0, 1.0 }, { "_IsAdjust", false, true }, { "_IsSubAdjust", false, nil } }
-- ... and as they were, when it is handed back. Only fields written back on the MoveController we set them on (no
-- call into the game): also for a copy whose enemy went (drop) - a pooled lycan comes out again on the same objects,
-- and left like a copy it would walk on the spot under its own AI. A saved value that is a copy's own (a copy before
-- it never given back: a reload whose scene couldn't be read) is put back as the game's usual one instead (the third
-- field: real lycans run with root motion 1.0 and adjust on; their sub-adjust changes with what they do, so it stays).
give_root_back = function(pp)                -- (declared above drop)
    if pp and pp.root and pp.mc then
        for i, c in ipairs(COPY_MC) do
            local v = pp.root[i]
            if v == nil or v == c[2] then v = c[3] end
            if v ~= nil then
                if type(v) == "number" then v = v + 0.0 end
                pcall(pp.mc.set_field, pp.mc, c[1], v)
            end
        end
        pp.root = nil
    end
end
-- A copy is drawn where the friend's lines have it, but its capsule goes there on foot: a move across a wall or a door still shut here (the
-- baby, bots 2026-12-30) left it behind, up to 14 m, and as our game took the enemy over it snapped back to it - far off again, it went
-- straight back to the friend's game, and a boss then stays there 10 s: the baby walked past a player in the open. So it's brought along
-- first. Pure: s = { gap = m between the two, y, cy = their heights, dead, held = a scene or a grab moves it }
function coop8_enemies_body_left(s)
    if s.dead or s.held or not s.gap or s.gap < 0.6 then return false end
    return not coop8_enemies_pool(s.y) and not (s.cy and coop8_enemies_pool(s.cy))
end
local function bring_body(e)
    local tr = e.go:call("get_Transform")
    local cc = e.go:call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController"))
    local p, q = tr:call("get_Position"), cc and cc:call("get_Position")
    if not q or not e.mc then return end
    local l0 = layer0(e.go)
    local gap = ((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2 + (p.z - q.z) ^ 2) ^ 0.5
    if not coop8_enemies_body_left({ gap = gap, y = p.y, cy = q.y, dead = e.dead, held = l0 ~= nil and l0:call("get_Jacked") == true }) then return end
    e.mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(p.x, p.y, p.z), tr:call("get_Rotation"))
    E.move.brought = (E.move.brought or 0) + 1
    log(string.format("its body was left %.1f m behind, brought along: %s", gap, tostring(e.id)))
end
-- Only for an enemy confirmed this frame (validate): its AI back on.
release = function(id, why)                 -- (declared above drop)
    local pp = E.puppets[id]
    if not pp then return end
    E.puppets[id] = nil
    local e = E.tracked[id]
    give_root_back(pp)
    if e and e == pp.e then
        e.side_t = os.clock()
        let_go_layers(pp, e.go)
        local ok, err = pcall(bring_body, e)
        if not ok and (not coop8_err_new or coop8_err_new("enemy body", err)) then log("its body: " .. tostring(err)) end
        local th = safe(e.up.call, e.up, "get_think")
        if th then pcall(th.call, th, "requestThinkOn(System.Object)", e.up) end
        end_stale_move(e)
    end
    E.move.released = E.move.released + 1
    log("runs here again (" .. why .. "): " .. id)
end
coop8_enemies_release_all = function()
    if not validate(os.clock()) then return end
    for id in pairs(E.puppets) do release(id, "script reload") end
end

-- Held enemies (2026-12-01; owner 2026-11-30: "the lychan grab animations are not syncs between games"). While an
-- event drives an enemy's layer 0 - a lycan's grab: layer 0 Jacked, playing the grab's own bank 0 clip 0 in step with
-- the grabbed player's (bot A in the barn: g46 244 frames, g52 550) - the other game can't play that clip: the grab's
-- list is loaded only where the grab runs, and its own bank 0 clip 0 is another clip (131 frames; B's copy played
-- that). So, like the player's body (coop8_ghost's "pose" lines), the game that runs it sends the pose itself with each
-- snapshot (15 a second):
--   ep <id> <offset x y z> <hip x y z> <qx qy qz qw for each EP_JOINTS joint>
-- and the follower puts it on its copy just before drawing (each joint's local rotation, the offset's and the hip's
-- local positions; a lycan has 174 joints, these are the ones that carry the pose), blended between the poses around
-- the moment the friend's body is drawn at (coop8_pose_at: blended, not stepped 15 times a second; owner 2026-12-01:
-- "the animations for the other person being grabbed appear jittery"), and leaves the copy's own clips as they are
-- while it is held. A joint the runner's enemy doesn't have goes as 0 0 0 0 and is skipped; one ours doesn't have too.
-- At most EP_MAX lines go in a snapshot, for the held enemies nearest our player: with the body's "pose" line and a
-- fight's "e" lines, four "ep" lines would pass CoopNet's 6000 bytes, and it drops the whole snapshot (review
-- 2026-12-01: 8 lycans with 2 extra layers each, the pose line and 4 "ep" lines: 6324 bytes).
-- Compact (2026-12-01, as coop8_ghost's "posec"): written out as text an "ep" line was ~800 bytes, and with the grabbed
-- body's pose and the lycan's own "e" line a grab's snapshot passed the 1200 bytes Steam's legacy P2P sends unreliably:
-- CoopNet sent it reliably, and one lost packet held back the later ones until it was resent. Now each rotation is
-- coop8_ghost_q_pack's 7 characters (0.06 degrees at most off), ~280 bytes a line:
--   epc <id> <offset x y z> <hip x y z> <7 characters for each EP_JOINTS joint>
-- (the "ep" text form still read: a friend's game before v0.5.6, or no coop8_ghost to pack with)
local EP_JOINTS = { "Null_Offset", "Hip", "Spine_0", "Spine_1", "Spine_2", "Neck_0", "Neck_1", "Head", "FACIAL_C_Jaw",
    "L_Shoulder", "L_UpperArm", "L_Forearm", "L_Hand", "R_Shoulder", "R_UpperArm", "R_Forearm", "R_Hand",
    "L_Thigh", "L_Shin", "L_Foot", "L_Toe", "R_Thigh", "R_Shin", "R_Foot", "R_Toe" }
coop8_enemies_ep_joints = EP_JOINTS
local JAW_I = nil                       -- (FACIAL_C_Jaw's place in EP_JOINTS: the jaw sent with every line)
for i, n in ipairs(EP_JOINTS) do if n == "FACIAL_C_Jaw" then JAW_I = i end end
local EP_N = 6 + 4 * #EP_JOINTS
local EP_MAX = 2
local EP_HOLD = 0.1         -- s past the newest pose that it is still put on (then the copy's own clips again)
local EP_FRESH = 0.4        -- s: without the friend's clock (no sample yet), a pose older than this isn't put on
function coop8_enemies_ep_line(id, v)
    local pack = coop8_ghost_q_pack
    if not pack then
        local parts = { "ep", id }
        for i = 1, EP_N do parts[#parts + 1] = string.format("%.3f", v[i] or 0) end
        return table.concat(parts, " ")
    end
    local pos, q = {}, {}
    for i = 1, 6 do pos[i] = string.format("%.3f", v[i] or 0) end
    for k = 0, #EP_JOINTS - 1 do
        local o = 6 + 4 * k
        q[k + 1] = pack(v[o + 1] or 0, v[o + 2] or 0, v[o + 3] or 0, v[o + 4] or 0)
    end
    return "epc " .. id .. " " .. table.concat(pos, " ") .. " " .. table.concat(q)
end
-- Whether a puppet is held now, and (want_values) the pose to put on: blended at the friend body's moment rt when this
-- game knows the friend's clock, else the newest while fresh (now: the frame clock, which the poses' arrivals go by).
local function ep_now(pp, now, want_values, rt)
    local b = pp.ep_buf
    if not b or #b == 0 or now - (pp.ep_t or -100) > 1.0 then return false, nil end
    if not rt then
        if now - pp.ep_t >= EP_FRESH then return false, nil end
        return true, want_values and b[#b].v or nil
    end
    if rt > b[#b].t + EP_HOLD then return false, nil end
    -- held (its own clip left alone) from the first line, posed once the drawn moment reaches the first pose: before,
    -- it jumped into the grab up to DELAY early (t_grab_view 2026-12-01: 77 degrees off on a grab's first sample)
    if not want_values or rt < b[1].t then return true, nil end
    return true, (coop8_pose_at and coop8_pose_at(b, rt, 6)) or b[#b].v
end
function coop8_enemies_ep_parse(line)
    if line:sub(1, 4) == "epc " then
        local unpack = coop8_ghost_q_unpack
        local id, a, b, c, d, e, f, q = line:match("^epc (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)$")
        if not (id and unpack) or #q ~= 7 * #EP_JOINTS or not q:match("^[A-Za-z0-9+/]+$") then return nil end
        local v = {}
        for _, w in ipairs({ a, b, c, d, e, f }) do
            local n = tonumber(w)
            if not n then return nil end
            v[#v + 1] = n
        end
        for k = 0, #EP_JOINTS - 1 do
            local x, y, z, w = unpack(q, 1 + 7 * k)
            v[#v + 1], v[#v + 2], v[#v + 3], v[#v + 4] = x, y, z, w
        end
        return id, v
    end
    local id, rest = line:match("^ep (%S+) (.+)$")
    if not id then return nil end
    local v = {}
    for w in rest:gmatch("%S+") do
        local n = tonumber(w)
        if not n then return nil end
        v[#v + 1] = n
    end
    if #v ~= EP_N then return nil end
    return id, v
end
-- the enemy's EP_JOINTS joints (false where it has none), looked up once per tracked enemy; a lookup that missed some is
-- made again a second later (a body not set up yet finds none: kept for good, a lycan would send no jaw all its life).
-- Stale joints (playtest 2026-12-05: 26550 InvalidOperationException from via.Joint get/set_LocalRotation in a few
-- minutes, in both games): a lycan's joints looked up in its first moments out stopped being valid a moment later (the
-- floods began 44 ms after WallBreak's lycan came out in the owner's game, 8 ms after F_AddIn_Front_01's copy began
-- following in the friend's), and every snapshot and drawn frame called all of them again, for minutes. Now none are
-- looked up in an enemy's first EP_J_SETTLE s here, a call that fails drops the lookup (ep_joint_call), nothing more
-- is called on those joints, and they are looked up again at most every EP_J_AGAIN s.
local EP_J_SETTLE, EP_J_AGAIN = 1.0, 0.5
local function ep_joints_of(e)
    local now = os.clock()
    if e.ep_j_bad then
        if now < (e.ep_j_next or 0) then return nil end
        e.ep_j, e.ep_j_bad = nil, nil
    end
    if now - (e.t0 or 0) < EP_J_SETTLE then return nil end
    if not e.ep_j or (e.ep_j_retry and now >= e.ep_j_retry) then
        local tr = safe(e.go.call, e.go, "get_Transform")
        if not tr then return nil end
        e.ep_j, e.ep_j_next = {}, now + EP_J_AGAIN
        local found = 0
        for i, n in ipairs(EP_JOINTS) do
            e.ep_j[i] = safe(tr.call, tr, "getJointByName", n) or false
            if e.ep_j[i] then found = found + 1 end
        end
        e.ep_j_retry = found < #EP_JOINTS and now + 1.0 or nil
    end
    return e.ep_j
end
-- a call on one of e's joints: its result and true, or nil and false - and then the lookup is stale (see above)
local function ep_joint_call(e, j, method, arg)
    local ok, r
    if arg == nil then ok, r = pcall(j.call, j, method) else ok, r = pcall(j.call, j, method, arg) end
    if ok then return r, true end
    e.ep_j_bad = true
    e.ep_j_next = math.max(e.ep_j_next or 0, os.clock() + EP_J_AGAIN)
    return nil, false
end
local function ep_values(e)
    local js = ep_joints_of(e)
    if not js then return nil end
    local v = {}
    for i = 1, 2 do
        local p = js[i] and ep_joint_call(e, js[i], "get_LocalPosition")
        if e.ep_j_bad then return nil end
        v[#v + 1], v[#v + 2], v[#v + 3] = p and p.x or 0, p and p.y or 0, p and p.z or 0
    end
    for _, j in ipairs(js) do
        local q = j and ep_joint_call(e, j, "get_LocalRotation")      -- (none: 0 0 0 0, skipped by the follower)
        if e.ep_j_bad then return nil end
        v[#v + 1], v[#v + 2], v[#v + 3], v[#v + 4] = q and q.x or 0, q and q.y or 0, q and q.z or 0, q and q.w or 0
    end
    return v
end
-- the enemy's jaw joint's local turn, or nil
local function jaw_of(e)
    local js = JAW_I and ep_joints_of(e)
    local j = js and js[JAW_I]
    return j and ep_joint_call(e, j, "get_LocalRotation") or nil
end
E.ep_values, E.jaw_of = ep_values, jaw_of            -- (dev test t_ep_joint_stale)

-- A snapshot over CoopNet's 6000 bytes is dropped whole - the friend's body's pose and every enemy line with it (review
-- 2026-12-01: the jaw, longer layer words and dead enemies' lines made the lines longer, in the village a score of
-- enemies, villagers among them, are out). So the "e" lines go nearest our player first, E_LINES_BUDGET bytes at most
-- (about 15 lycans); a farther one left out is run by both games for a moment, and the nearer player's keeps it. Pure:
--   coop8_enemies_fit_lines(items, budget) -> lines     items = { { d = distance, line = "e ..." } }
local E_LINES_BUDGET = 3000
function coop8_enemies_fit_lines(items, budget)
    table.sort(items, function(a, b) return a.d < b.d end)
    local out, n = {}, 0
    for _, it in ipairs(items) do
        n = n + #it.line + 1
        if n > budget then break end
        out[#out + 1] = it.line
    end
    return out
end
coop8_snapshot_providers = coop8_snapshot_providers or {}
coop8_snapshot_providers[#coop8_snapshot_providers + 1] = function(now)
    if coop8_enemies_gen ~= GEN then return nil end
    if not confirm(now) then return nil end
    if coop8_event_running and coop8_event_running(now) then return nil end     -- a scene moves its own actors
    local me = player()
    local mp = me and pos_of(me)
    if not mp then return nil end
    local items, held = {}, {}
    for id, e in pairs(E.tracked) do
        -- (and a dead one for DEATH_LINES_S: its death, played on the friend's copy - see DEATH_LINES_S)
        if (not e.dead or (e.dead_t and now - e.dead_t < DEATH_LINES_S)) and not E.puppets[id] and puppetable(id) then
            local tr = safe(e.go.call, e.go, "get_Transform")
            local p = tr and safe(tr.call, tr, "get_Position")
            -- (our player's game over: her last form goes on with whoever still stands, it would be held here for good)
            if p and not coop8_enemies_pool(p.y) and not (e.part and E.over_here()) then
                local q = safe(tr.call, tr, "get_Rotation")
                local l0 = layer0(e.go)
                local bank, mid = l0 and safe(l0.call, l0, "get_MotionBankID") or 0, l0 and safe(l0.call, l0, "get_MotionID") or 0
                if q then
                    -- (its jaw too, see coop8_enemies_jaw_token)
                    local jaw = jaw_of(e)
                    -- (a dead one's lines end in " D": the friend's copy dies too if it hasn't, see the handler)
                    -- (one our player has claimed goes first: cut, the friend's game would never follow it)
                    local claimed = coop8_enemies_aggro_active(E.aggro[id], now, true)
                    items[#items + 1] = { d = claimed and -1 or dist(p, mp), line = string.format("e %s %.3f %.3f %.3f %.4f %.4f %.4f %.4f %d %d %.1f %.2f %.1f", id, p.x, p.y, p.z,
                        q.x, q.y, q.z, q.w, bank, mid, l0 and safe(l0.call, l0, "get_Frame") or 0, l0 and safe(l0.call, l0, "get_Speed") or 1, dist(p, mp))
                        .. extra_layers(e.go) .. (jaw and coop8_enemies_jaw_token(jaw) or "") .. (e.dead and " D" or "") }
                    -- held by an event (a grab): its pose too, below (see EP_JOINTS)
                    if l0 and safe(l0.call, l0, "get_Jacked") == true then held[#held + 1] = { id = id, e = e, d = dist(p, mp) } end
                end
            end
        end
    end
    local lines = coop8_enemies_fit_lines(items, E_LINES_BUDGET)
    E.move.sent = E.move.sent + #lines
    E.move.cut = (E.move.cut or 0) + (#items - #lines)
    -- the held ones' poses, the EP_MAX nearest our player (whom a grab holds)
    table.sort(held, function(a, b) return a.d < b.d end)
    for i = 1, math.min(EP_MAX, #held) do
        local v = ep_values(held[i].e)
        if v then
            lines[#lines + 1] = coop8_enemies_ep_line(held[i].id, v)
            E.move.ep_sent = (E.move.ep_sent or 0) + 1
        end
    end
    return lines
end

-- (playtest 2026-12-05) An enemy that just came out here plays its entrance as the game's own for PUPPET_SETTLE s
-- before it follows the friend's: the barn's rallying lycan was made a copy 0.05 s after it came out, 0.45 s before the
-- friend's game crashed. (e.t0: when validate first saw it, os.clock)
local PUPPET_SETTLE = 1.0
-- (playtest 2026-12-19, the castle cellar: an enemy killed here on the friend's word was made a copy 0.05 s later, its
-- death not yet read, and its AI - which plays its burn to ash - switched off) Nor for KILL_HOLD s after a kill here.
local KILL_HOLD = 5.0
function coop8_enemies_can_follow(e, now)
    local k = math.max(e.kill_t or -1e9, e.friend_kill_t or -1e9)
    if now - k < KILL_HOLD then return false end
    return e.t0 == nil or now - e.t0 >= PUPPET_SETTLE
end
-- A copy the friend killed runs here again before the kill is made: its own AI plays its death (same playtest: the
-- friend's kills stood there whole in the host's game, no ash).
function coop8_enemies_kill_frees(is_copy) return is_copy == true end
coop8_snapshot_handlers = coop8_snapshot_handlers or {}
local function on_snapshot(lines, t_friend, now)
    if coop8_enemies_gen ~= GEN then return end
    if coop8_mercs_one_world and not coop8_mercs_one_world(coop8_slot or 1) then return end      -- (they play another run of The Mercenaries)
    local slot = coop8_slot or 1
    if many() and is_host() then E.hear(lines, slot, now) end
    if not confirm(now) then return end
    if coop8_event_running and coop8_event_running(now) then return end         -- no puppets while a scene runs here
    local me = player()
    local mp = me and pos_of(me)
    if not mp then return end
    -- (one of us down: the standing player's game runs them, see coop8_enemies_down_rule)
    local rule = coop8_enemies_down_rule(coop8_revive ~= nil and coop8_revive.downed == true, coop8_enemies_friend_down(E.friend_down_t, os.clock()))
    for _, line in ipairs(lines) do
        if line:sub(1, 3) == "ep " or line:sub(1, 4) == "epc " then     -- a held enemy's pose (after the "e" lines)
            local pid, v = coop8_enemies_ep_parse(line)
            local pp = pid and E.puppets[pid]
            if pp and pp.e == E.tracked[pid] and (pp.from or 1) == slot then
                pp.ep_buf = pp.ep_buf or {}
                -- (20 kept: see LINE_KEEP)
                if coop8_pose_push then coop8_pose_push(pp.ep_buf, t_friend or now, v, 20)
                else pp.ep_buf = { { t = t_friend or now, v = v } } end
                pp.ep_t = now
                E.move.ep_recv = (E.move.ep_recv or 0) + 1
            end
        end
        local id, rest = line:match("^e (%S+) (.+)$")
        local e = id and E.tracked[id]
        if id and not e and not rest:find(" D", 1, true) then              -- (alive there, not out here: see E.unseen)
            E.unseen[id] = os.clock()
            local x, y, z = rest:match("^(%S+) (%S+) (%S+)")
            x, y, z = tonumber(x), tonumber(y), tonumber(z)
            E.unseen_at[id] = x and y and z and { x, y, z } or nil
            if E.gave_up[id] then E.gave_up[id] = nil E.spawn_retry[id] = { n = SPAWN_RETRIES, t = os.clock() } end
        end
        -- (a dead one only while it is our copy: its death is played from the lines, see DEATH_LINES_S)
        local pp0 = e and E.puppets[id]
        if e and (not e.dead or (pp0 and pp0.e == e)) and puppetable(id) then    -- (a friend before v0.5 still sends its Duke)
            local f, xl, jaw, dead_there = {}, nil, nil, false
            for w in rest:gmatch("%S+") do
                local li, lb, lm, lf, lbl, lmk, lmd = w:match("^L(%d+):(%d+):(%d+):(-?[%d%.]+):?([%d%.]*):?(%d*):?(%d*)$")
                if li then xl = xl or {} xl[tonumber(li)] = { tonumber(lb), tonumber(lm), tonumber(lf), tonumber(lbl), tonumber(lmk), tonumber(lmd) }
                elseif w == "D" then dead_there = true
                else
                    local jq = coop8_enemies_jaw_parse(w)
                    if jq then jaw = jq
                    elseif #f < 12 then f[#f + 1] = tonumber(w) end
                end
            end
            jaw = jaw or { 0, 0, 0, 0 }
            if #f >= 12 then
                E.move.recv = E.move.recv + 1
                local p = pos_of(e.go)
                local out_here = p and not coop8_enemies_pool(p.y)
                local d_me = out_here and dist(p, mp) or 1e9
                local d_friend = f[12]
                local stay = false                     -- (the baby and a player hidden from it: coop8_hide.lua)
                if coop8_hide_seeks and coop8_hide_seeks(id) then d_me, d_friend, stay = coop8_hide_dists(d_me, d_friend, coop8_hide_we(), coop8_hide_they()) end
                local pp = E.puppets[id]
                local turn = E.line_turn(id, pp and pp.e == e and pp or nil, slot, now)
                if not turn then                                         -- (another friend's game runs it)
                elseif pp and pp.e == e then
                    local take
                    take, pp.nearer_since = coop8_enemies_take_back(d_me, d_friend, pp.nearer_since, now)
                    if e.dead then take = false end                      -- (its death stays the runner's)
                    if coop8_enemies_aggro_active(E.aggro[id], now, false) then take = false end     -- (it goes for the friend)
                    if rule == "take" and not e.dead then take = out_here == true and pp.ep_buf == nil      -- (held: their grab plays out there)
                    elseif rule == "follow" then take = false
                    elseif take and (stay or not E.may_change(id, e, now)) then take = false end
                    if E.side(e) then take = false end                   -- (it stays there, down or not)
                    if many() then take = false end                      -- (the host says when: E.own_pass)
                    if take and rule == "take" then pcall(E.sink_back, id, e) end
                    if take then release(id, rule == "take" and "the friend is down" or "we are clearly nearer")      -- the friend then follows ours
                    else
                        -- dead there and not here (its "ekill" lost or not applied): it dies here too, its death played
                        -- from these lines; dead here and still alive there a second on: our "ekill" is sent again
                        -- (review 2026-12-01)
                        if dead_there and not e.dead then kill_here(e, "dead in the friend's game")
                        elseif e.dead and not dead_there and e.dead_t and now - e.dead_t > 1.0 and now - (pp.kill_sent_t or -100) > 1.0 then
                            pp.kill_sent_t = now
                            if coop8_send_event then coop8_send_event("ekill " .. id) E.mine[id] = true E.sent = E.sent + 1 end
                        end
                        pp.s, pp.recv, pp.xl = f, now, xl
                        -- kept to be played back at the friend body's moment (see coop8_enemies_line_at); a friend
                        -- that sends no clock is followed on its newest line, as before
                        if t_friend then
                            pp.lines = pp.lines or {}
                            coop8_enemies_line_push(pp.lines, t_friend, { f[1], f[2], f[3], f[4], f[5], f[6], f[7], jaw[1], jaw[2], jaw[3], jaw[4] }, f, xl)
                        end
                    end
                -- Only an enemy our own game has brought out: pulling one out of the pool ourselves (v0 did, for
                -- the church-yard scene's lycans) fights the game's own spawning; bot B froze there (2026-11-27).
                -- The friend's game runs it when its player is nearer by OWN_MARGIN, or in a tie when the friend's
                -- game is the host (see is_host). Only a game that receives lines takes a puppet, and a puppet sends
                -- none, so the two games settle on one runner.
                -- (the friend's player hurt it: followed whoever is nearer; ours did: never followed while that holds)
                -- (nor one an event drives here - it holds our player in a grab: this game must play that grab out)
                -- (with more than one friend: the host said that friend's game runs it, E.line_turn)
                elseif out_here and not e.dead and coop8_enemies_can_follow(e, os.clock()) and (many() or E.side(e) ~= "ours")
                    and (many() or rule == "follow" or E.side(e) or not coop8_enemies_aggro_active(E.aggro[id], now, true))
                    and not (layer0(e.go) and safe(layer0(e.go).call, layer0(e.go), "get_Jacked") == true)
                    and safe(E.in_own_grab, e) ~= true      -- (its grab has begun: see coop8_enemies_grab_cut)
                    and (many() or rule == "follow" or E.side(e) or (rule ~= "take" and (coop8_enemies_aggro_active(E.aggro[id], now, false)
                        or d_friend + OWN_MARGIN < d_me or (math.abs(d_me - d_friend) <= OWN_MARGIN and not is_host())))) then
                    -- The game's own switch (ThinkBase.requestThinkOff / requestThinkOn, keyed by the asker; RE7 has
                    -- the same). Disabling the Think component instead froze the game when the story then removed
                    -- the enemy (scripted lycans at c02_1_Main 1400 and 1500, 2026-11-27).
                    local th = safe(e.up.call, e.up, "get_think")
                    if th then pcall(th.call, th, "requestThinkOff(System.Object)", e.up) end
                    local pp2 = { id = id, e = e, s = f, recv = now, taken = now, xl = xl, from = slot }
                    if t_friend then
                        pp2.lines = {}
                        coop8_enemies_line_push(pp2.lines, t_friend, { f[1], f[2], f[3], f[4], f[5], f[6], f[7], jaw[1], jaw[2], jaw[3], jaw[4] }, f, xl)
                    end
                    E.puppets[id] = pp2
                    e.side_t = now
                    E.move.taken = E.move.taken + 1
                    log("follows the friend's: " .. id)
                end
            end
        end
    end
end

coop8_snapshot_handlers[#coop8_snapshot_handlers + 1] = on_snapshot
if coop8_snapshot_any then coop8_snapshot_any[on_snapshot] = true end
-- the moment friend k's lines are drawn at, on their clock
local function render_time_of(k, dnow)
    if not coop8_ghost_render_time then return nil end
    if k == (coop8_slot or 1) then return coop8_ghost_render_time(dnow) end
    if not coop8_slots_on[k] then return nil end
    local was = coop8_use(k)
    local ok, rt = pcall(coop8_ghost_render_time, dnow)
    coop8_use(was)
    return ok and rt or nil
end

-- With more than one friend, 5 times a second: the host looks at who runs each enemy (coop8_enemies_assign) and tells
-- it; everybody takes back the copies that are theirs to run now.
function E.assign_all(now, seen)
    local players = {}
    local me = player()
    local mp = seen and me and (coop8_in_play == nil or coop8_in_play()) and pos_of(me) or nil
    if mp then players[0] = { x = mp.x, y = mp.y, z = mp.z, down = coop8_revive ~= nil and coop8_revive.downed == true, hid = coop8_hide_we_lost ~= nil and coop8_hide_we_lost() } end
    for _, f in ipairs(coop8_friends_here(now)) do
        local was = coop8_use(f.k)
        local apart = coop8_join_state and coop8_join_state.friend_apart == true
        local down = coop8_enemies_friend_down(E.friend_down_t, os.clock())
        local hid = coop8_hide_they ~= nil and coop8_hide_they()
        coop8_use(was)
        if not apart then players[f.k] = { x = f.s.px, y = f.s.py, z = f.s.pz, down = down, hid = hid } end
    end
    local at = {}
    for id, h in pairs(E.heard) do
        local newest = nil
        for k, l in pairs(h) do
            if now - l.t > E.LACK_S then h[k] = nil elseif not newest or l.t > newest.t then newest = l end
        end
        if not newest then E.heard[id] = nil elseif not newest.dead then at[id] = newest end
    end
    local held = {}
    if seen then
        for id, e in pairs(E.tracked) do
            if e.dead then at[id] = nil
            else
                local p = pos_of(e.go)
                if p and not coop8_enemies_pool(p.y) then
                    at[id] = { x = p.x, y = p.y, z = p.z, ours = true }
                    if not E.puppets[id] then
                        local l0 = layer0(e.go)
                        held[id] = l0 ~= nil and safe(l0.call, l0, "get_Jacked") == true or safe(E.in_own_grab, e) == true
                    end
                end
            end
        end
    end
    for id, p in pairs(at) do
        if puppetable(id) then
            local ps, h = {}, E.heard[id] or {}
            local te = seen and E.tracked[id]
            local stays = te and not te.dead and not E.may_change(id, te, now) or false      -- (whoever runs him keeps him)
            for k, pl in pairs(players) do
                if k ~= 0 or p.ours then
                    ps[k] = { d = dist(pl, p), down = pl.down, heard = h[k] and h[k].t, held = stays and not pl.down or k == 0 and held[id] == true or k ~= 0 and h[k] ~= nil and h[k].held == true }
                end
            end
            local r = E.asg[id] or {}
            E.asg[id] = r
            if coop8_hide_seeks and coop8_hide_seeks(id) then
                for k, q in pairs(ps) do q.hid = players[k].hid end
                coop8_hide_players(ps, r.cur, r.lacks)
            end
            r.seen = now
            if coop8_enemies_assign(r, ps, now) then
                if te then te.side_t = now end               -- (also from one guest to another: may_change counts from here)
                local w = E.own_word(id)
                if w and coop8_send_event then coop8_send_event(w) end
                log("run by " .. (r.cur == 0 and "this game" or "friend " .. r.cur .. "'s") .. ": " .. id)
            end
        end
    end
    for id, r in pairs(E.asg) do if now - (r.seen or now) > 60 then E.asg[id] = nil else r.seen = r.seen or now end end
end
function E.own_pass(now)
    if not many() then
        -- (the host's word stays on a guest: it can come before CoopNet here lists the friend it is about, and it is said once)
        if next(E.asg) or next(E.heard) then E.asg, E.heard = {}, {} end
        if next(E.own) and is_host() then E.own = {} end
        return
    end
    if now - (E.asg_t or 0) < 0.2 and now >= (E.asg_t or 0) then return end
    E.asg_t = now
    local okv, seen = pcall(confirm, now)
    seen = okv and seen == true
    if is_host() then E.assign_all(now, seen) end
    if not seen then return end
    for id, pp in pairs(E.puppets) do
        local e = E.tracked[id]
        if e and pp.e == e and not e.dead and E.runner(id) == 0 then
            pcall(E.sink_back, id, e)                    -- (as for two: under the floor with the one who is down)
            release(id, "it is ours to run")
            if e.hit_t and now - e.hit_t < 3 then e.provoke_t = now + 0.15 end          -- (as an aggro hit's, see poll)
        end
    end
end

local last_frame_t = nil
-- only_due: no player out (a scene parks ours at the origin; a load's last moments) - the copies aren't moved, but those
-- due are still given back (review 2026-12-01: a scene starting then left them AI-less, without root motion).
local function move_puppets(now, only_due, dnow)
    dnow = dnow or now
    local dt = last_frame_t and math.min(dnow - last_frame_t, 0.1) or 0.016
    last_frame_t = dnow
    if next(E.puppets) ~= nil and coop8_event_running and coop8_event_running(now) then
        for id in pairs(E.puppets) do release(id, "a scene started here") end
        return
    end
    local rts = {}
    for id, pp in pairs(E.puppets) do
        local e = E.tracked[id]
        local k = pp.from or 1
        if rts[k] == nil then rts[k] = render_time_of(k, dnow) or false end
        local rt = rts[k] or nil
        if e ~= pp.e or not e then
            E.puppets[id] = nil E.move.released = E.move.released + 1 give_root_back(pp)
            if pp.e then E.left_off[pp.e.addr] = os.clock() end
        -- (a dead copy stays one while the runner's lines come: they play its death, see DEATH_LINES_S)
        elseif now - pp.recv > PUPPET_TIMEOUT then release(id, (e.dead and "dead, its death played" or "no word from the friend") .. ", no line for " .. PUPPET_TIMEOUT .. " s")
        -- (and not for ever: dead here while the friend's lines still show it alive - review 2026-12-01)
        elseif e.dead and e.dead_t and now - e.dead_t > DEATH_LINES_S + PUPPET_TIMEOUT then release(id, "dead here, still alive in the friend's game")
        elseif not only_due then
            -- the line at the moment the friend's body is drawn: played back (see coop8_enemies_line_at); without the
            -- friend's clock (no sample of theirs yet) the newest, closed on as before
            local v, cur = nil, nil
            if rt and pp.lines and #pp.lines > 0 then v, cur = coop8_enemies_line_at(pp.lines, rt) end
            local s = cur and cur.f or pp.s
            if cur then note_layers(pp, cur.xl, now) else note_layers(pp, pp.xl, now) end
            local tx, ty, tz = s[1], s[2], s[3]
            local target = Quaternion.new(s[7], s[4], s[5], s[6])          -- (w, x, y, z)
            if v then tx, ty, tz, target = v[1], v[2], v[3], Quaternion.new(v[7], v[4], v[5], v[6]) end
            e.mc = e.mc or safe(e.go.call, e.go, "getComponent(System.Type)", sdk.typeof("app.MoveController"))
            -- its clip doesn't move it and nothing pushes it while it is a copy (COPY_MC; kept so every frame: this game
            -- may set them again)
            if e.mc then
                if not pp.root then
                    pp.mc, pp.root = e.mc, {}
                    for i, c in ipairs(COPY_MC) do pp.root[i] = safe(e.mc.get_field, e.mc, c[1]) end
                end
                for _, c in ipairs(COPY_MC) do
                    if safe(e.mc.get_field, e.mc, c[1]) ~= c[2] then
                        pcall(e.mc.set_field, e.mc, c[1], c[2])
                        E.move.copy_mc = (E.move.copy_mc or 0) + 1
                    end
                end
            end
            local tr = safe(e.go.call, e.go, "get_Transform")
            local p = tr and safe(tr.call, tr, "get_Position")
            -- (a copy the game has parked in the pool stays there: never lifted out onto its line - review 2026-12-01)
            if p and not coop8_enemies_pool(p.y) then
                local gliding = pp.taken and now - pp.taken < HANDOVER_S
                local snap = gliding and HANDOVER_SNAP or SNAP_DIST
                -- played back: put on the lines' place, plus what is left of where it was when this game started
                -- following it (that offset fades with HANDOVER_TAU; none past HANDOVER_SNAP: warped there)
                local o = nil
                if v then
                    if not pp.off then
                        pp.off = { p.x - tx, p.y - ty, p.z - tz }
                        if dist(p, { x = tx, y = ty, z = tz }) > HANDOVER_SNAP then pp.off = { 0, 0, 0 } end
                    end
                    o = pp.off
                    local k = math.exp(-dt / HANDOVER_TAU)
                    o[1], o[2], o[3] = o[1] * k, o[2] * k, o[3] * k
                end
                local wx, wy, wz = tx + (o and o[1] or 0), ty + (o and o[2] or 0), tz + (o and o[3] or 0)
                local d = dist(p, { x = wx, y = wy, z = wz })
                local far = d > snap
                local warp, warped = false, false
                warp, pp.off_since = coop8_enemies_unstick(d, pp.off_since, pp.warp_t, now, snap, gliding)
                -- (never out of the pool: a copy parked there isn't lifted out by a warp, review 2026-12-01)
                if warp and not coop8_enemies_pool(p.y) then
                    -- far off, or stuck (see coop8_enemies_unstick): the game's own warp, past a roof's edge or a wall
                    pp.warp_t = now
                    warped = e.mc ~= nil and pcall(e.mc.call, e.mc, "warp(via.vec3, via.Quaternion)", Vector3f.new(tx, ty, tz), target)
                    if warped then
                        if o then o[1], o[2], o[3] = 0, 0, 0 end
                        E.move.warps = (E.move.warps or 0) + 1
                        pp.warps = (pp.warps or 0) + 1
                        if not pp.warp_log_t or now - pp.warp_log_t > 10 then
                            pp.warp_log_t = now
                            log(string.format("put on its line (%.1f m off): %s", d, id))
                        end
                    end
                end
                if not warped and v then
                    -- exactly there (just before drawing, see PrepareRendering below), turned as the lines say (turned
                    -- towards it while a handover glides)
                    pcall(tr.call, tr, "set_Position", Vector3f.new(wx, wy, wz))
                    pp.wx, pp.wy, pp.wz = wx, wy, wz                 -- (where we put it: the tests compare the drawn place)
                    local q = gliding and safe(tr.call, tr, "get_Rotation")
                    local okq, nq = false, nil
                    if q then okq, nq = pcall(function() return q:slerp(target, 1 - math.exp(-dt / ROT_TAU)) end) end
                    pcall(tr.call, tr, "set_Rotation", okq and nq or target)
                elseif not warped then
                    local a = far and 1 or (1 - math.exp(-dt / (gliding and HANDOVER_TAU or POS_TAU)))
                    pcall(tr.call, tr, "set_Position", Vector3f.new(p.x + (tx - p.x) * a, p.y + (ty - p.y) * a, p.z + (tz - p.z) * a))
                    local q = safe(tr.call, tr, "get_Rotation")
                    if q then
                        local b = far and 1 or (1 - math.exp(-dt / ROT_TAU))
                        local okq, nq = pcall(function() return q:slerp(target, b) end)
                        pcall(tr.call, tr, "set_Rotation", okq and nq or target)
                    end
                end
            end
            -- held by an event in the friend's game (its pose comes in "ep" lines and is put on before drawing): its own
            -- clips are left as they are - the clip the friend's game names isn't the one it plays here
            local held = ep_now(pp, now, false, rt)
            if not held and pp.ep_buf then pp.ep_buf = nil end         -- (the hold is over: a later one starts afresh)
            -- the runner's jaw, blended (see coop8_enemies_jaw_token); a held one's comes with its pose
            if v and not held and JAW_I and v[11] and not (v[8] == 0 and v[9] == 0 and v[10] == 0 and v[11] == 0) then
                local js = ep_joints_of(e)
                local j = js and js[JAW_I]
                if j then ep_joint_call(e, j, "set_LocalRotation", Quaternion.new(v[11], v[8], v[9], v[10])) end
            end
            if change_motion and not held then play_extra_layers(pp, e.go, now) end
            local l0 = layer0(e.go)
            if l0 and change_motion and not held then
                local bank, mid = safe(l0.call, l0, "get_MotionBankID"), safe(l0.call, l0, "get_MotionID")
                if (bank ~= s[8] or mid ~= s[9]) and (pp.clip ~= s[8] * 100000 + s[9] or now - (pp.clip_t or 0) > 1.0) then
                    pp.clip, pp.clip_t = s[8] * 100000 + s[9], now
                    pcall(change_motion.call, change_motion, l0, math.floor(s[8]), math.floor(s[9]), s[10] + 0.0, 6.0, 2, 0)
                elseif bank == s[8] and mid == s[9] then
                    local fr = safe(l0.call, l0, "get_Frame")
                    if fr and math.abs(fr - s[10]) > 20 then pcall(l0.call, l0, "set_Frame", s[10] + 0.0) end
                    pcall(l0.call, l0, "set_Speed", s[11] + 0.0)
                end
            end
        end
    end
end

-- Pool slots held by finished enemies (2026-11-28) ------------------------------------------------------------
-- A request of ours that waits for a free pool slot (E.spawn_retry, state "preparation") gets one when an enemy is
-- put back. The game puts back an enemy whose spawn point the story finished only once the player is far away, so
-- in co-op the friend's next wave could wait here for minutes. While a request of ours waits, an enemy whose spawn
-- point is finished (here, or in the friend's game) is put back with its own EnemyOrder.requestKill() when it is
-- hidden here or more than FREE_DIST from our player. A visible enemy near the player is never taken away.
-- Bot test (copy B, barn, 2026-11-28 17:05): pool 8/8 awake, a 9th request waited in preparation; requestKill on
-- one lycan's order put it back at once and the waiting lycan came out into that slot.
E.friend_done = E.friend_done or {}
E.freed = E.freed or {}
local FREE_EVERY, FREE_DIST, FREE_AGAIN, FREE_MAX = 2.0, 30.0, 10.0, 2
-- (playtest 2026-12-05) A finished lycan is asked back at most FREE_MAX times, FREE_AGAIN s apart: the friend's game
-- asked the same hidden lycan back every 10 s, nine times in 80 s, the last 0.7 s before the barn's rallying
-- lycan came out into its slot and the game crashed. (rec: { n = times asked, t = last time }, per lycan and requester)
function coop8_enemies_free_ok(rec, now)
    if not rec then return true end
    return rec.n < FREE_MAX and now - rec.t >= FREE_AGAIN
end
local free_t = 0
local function free_pool_slots(now)
    if now - free_t < FREE_EVERY then return end
    free_t = now
    if next(E.spawn_retry) == nil then return end
    -- never during a scene or player event: the scene may be using the enemy, and the game parks the player object
    -- at (0, 0, 0) then, so every enemy looks "far" (bot B, barn walk moment c21e156, 2026-11-28)
    if coop8_event_running and coop8_event_running(now) then return end
    local pools = find_all("app.SpawnInstancePool")
    if not pools then return end
    -- spawn point name -> finished (a name used in several folders counts only when all of them are finished)
    local fin = {}
    for id, l in pairs(E.live or {}) do
        local name = id:match("[^/]+$")
        local f = E.friend_done[id] == true or safe(l.info.call, l.info, "get_isCompleted") == true
        if fin[name] == nil then fin[name] = f else fin[name] = fin[name] and f end
    end
    local me = player()
    local mp = me and pos_of(me)
    for _, pool in ipairs(pools) do
        local list = safe(pool.get_field, pool, "SpawnInstanceList")
        local n = list and safe(list.call, list, "get_Count") or 0
        for i = 0, n - 1 do
            local s = safe(list.call, list, "get_Item", i)
            local go = s and safe(s.call, s, "get_instance")
            local a = addr(go)
            if go and a and safe(go.call, go, "get_UpdateSelf") == true then
                local req = s:get_field("LatestRequester")
                local name = type(req) == "string" and req:match("^(%S+)") or nil
                local key = name and (tostring(a) .. " " .. name)
                if name and fin[name] == true and coop8_enemies_free_ok(E.freed[key], now) then
                    local drawn = safe(go.call, go, "get_DrawSelf") == true
                    local p = pos_of(go)
                    local far = mp and p and dist(mp, p) > FREE_DIST
                    if not drawn or far then
                        local order = safe(s.call, s, "get_order")
                        local ok = order ~= nil and pcall(order.call, order, "requestKill")
                        local rec = E.freed[key]
                        E.freed[key] = { n = (rec and rec.n or 0) + 1, t = now }
                        log("put back in the pool (its spawn point is finished; a waiting enemy needs the slot): " .. name
                            .. (drawn and "" or " (hidden)") .. " ok=" .. tostring(ok))
                    end
                end
            end
        end
    end
end

-- Held poses on our copies (see EP_JOINTS), just before drawing, after move_puppets (an enemy validate confirmed).
local function put_held_poses(now, dnow)
    local rts = {}
    for id, pp in pairs(E.puppets) do
        local e = E.tracked[id]
        local k = pp.from or 1
        if rts[k] == nil then rts[k] = render_time_of(k, dnow or now) or false end
        local rt = rts[k] or nil
        if e and e == pp.e then
            local held, v = ep_now(pp, now, true, rt)
            local js = held and v and ep_joints_of(e)
            if js then
                for i, j in ipairs(js) do
                    local k = 6 + (i - 1) * 4
                    local x, y, z, w = v[k + 1], v[k + 2], v[k + 3], v[k + 4]
                    if j and x and not (x == 0 and y == 0 and z == 0 and w == 0) then    -- (0 0 0 0: none on the runner's)
                        if i <= 2 then ep_joint_call(e, j, "set_LocalPosition", Vector3f.new(v[i * 3 - 2], v[i * 3 - 1], v[i * 3])) end
                        if not e.ep_j_bad then ep_joint_call(e, j, "set_LocalRotation", Quaternion.new(w, x, y, z)) end
                    end
                    if e.ep_j_bad then break end            -- (stale: no more calls on them, see ep_joints_of)
                end
            end
        end
    end
end
-- Our copies are moved just before drawing (2026-12-01): after this frame's clips, MoveControllers and physics, so a
-- copy is drawn exactly where its lines put it. Moved at the end of the frame instead, the next frame's MoveController
-- took the move as one of its character controller, swept it, and drew the copy where the capsule stopped - at a roof's
-- edge it was leaping off, at a wall the friend's lycan had broken there - or pushed it out of what it overlapped:
-- 0.3-1.9 m off its lines for a frame or more (bot B, barn fight; its own warp each frame fired the lycan's warp
-- handlers - foot and hand IK restarted - and still left 1.3% of frames 0.2 m+ off). The capsule follows by its own
-- sweeps; one stuck is warped (coop8_enemies_unstick). Then the held poses (see EP_JOINTS).
-- The SAFETY RULE holds here too: confirm looks again - this frame's update (where the story destroys enemies) ran
-- after the end-of-frame scan, and validate's 2 ms reuse window can reach over that update on a fast frame (review
-- 2026-12-01) - and only enemies it confirmed are touched; not in a scene transition (the enemies go with a load). With
-- no player out (coop8_in_play false: a scene parks ours at the origin, a load's last moments) the copies aren't moved
-- or posed, but those due are given back (move_puppets' only_due). Its scan holds for the rest of the frame (P_REUSE).
-- The moment the copies are drawn at for this frame: the friend's body's, the draw clock (v0.5.8; by os.clock() here -
-- read at a moment of the frame that wanders, in 1 ms steps - they stepped 0.86-1.19 of the frame's time, up to 21 ms
-- apart from the body; by the frame clock they went on by a stall in one frame, then at half the world's speed:
-- t_enemy_draw_clock). Their timeouts go by the frame clock, as the friend's lines' arrivals (book_now).
local function book_now() return coop8_frame_clock and coop8_frame_clock() or os.clock() end
local function draw_now() return coop8_draw_clock and coop8_draw_clock() or book_now() end
coop8_enemies_draw_now = draw_now
re.on_pre_application_entry("PrepareRendering", function()
    if coop8_enemies_gen ~= GEN then return end
    E.frame_new()
    if next(E.puppets) == nil then return end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then return end
    local now, dnow = book_now(), draw_now()
    valid_t, conf_t, p_conf_t = -1, -1, -2
    local okv, v = pcall(confirm, now)
    if not okv then log("validate error: " .. tostring(v)) return end
    if not v then return end
    E.frame_held()
    local playing = not coop8_in_play or coop8_in_play()
    local ok, err = pcall(move_puppets, now, not playing, dnow)
    if not ok then log("puppet error: " .. tostring(err)) end
    if playing then
        ok, err = pcall(put_held_poses, now, dnow)
        if not ok and not E.ep_err then E.ep_err = true log("held pose error: " .. tostring(err)) end
    end
end)

-- Our world restarts (2026-12-02) -----------------------------------------------------------------------------
-- A load, a New Game or a Restart here starts a new world, and what the friend's game kept of our old one is stale:
-- our finished spawn points (its E.friend_done), the finishes, kills and spawns waiting there for an enemy to come out
-- (pending_done, pending_kill, pending_spawn) and the spawns it still asks its pool for on our word (spawn_retry).
-- Kept, they finished an enemy or put it back in the pool while it was alive in our new world, in the friend's game
-- only (bots 2026-12-01, bot B's log: after a load a lycan was missing in one game). So the friend's game is told, and
-- forgets them; our own load forgets nothing of the friend's world, which goes on as it was.
-- A Restart (game over or pause menu: our world back at its last checkpoint) is told as one: there the kills and
-- finishes made before the checkpoint still stand, so the friend keeps the ones waiting for an enemy to come out, and
-- we take back those our Restart undid (recheck_ours, "eundo"). Review 2026-12-02: the Restart's own load, 0.04 s
-- after GUIGameOver.onRestart (bot B), made it a load, and a lycan killed before the checkpoint came out alive in the
-- friend's game only.
--   eworld <load|new|retry>
-- Sent once the scene change has begun or our player object is gone (a request the game turned down sends nothing;
-- given up after 30 s), so it reaches the friend before anything of our new world. The hooks are coop8_kit's. A load
-- asked while a Restart waits for its scene change is the Restart's own (the pause menu's may fade out first).
local JUMP_FOR = 30.0
E.jump = nil
-- Other scripts hear our world's jumps too (coop8_world_jump_listeners[name] = function(kind): "retry", "load", "new";
-- the story script forgets the scenes played here, audit 2026-12-18): the hooks below are installed once, this is not.
coop8_world_jump_listeners = coop8_world_jump_listeners or {}
function coop8_enemies_on_jump(kind)
    if coop8_enemies_gen ~= GEN then return end
    for name, f in pairs(coop8_world_jump_listeners) do
        local ok, err = pcall(f, kind)
        if not ok then log("jump listener " .. tostring(name) .. ": " .. tostring(err)) end
    end
    if kind == "load" and E.jump and E.jump.kind == "retry" then return end
    E.jump = { kind = kind, t = os.clock() }
end
-- What we keep for the friend (E.mine): after a Restart it is all looked at again once we're in play (E.recheck); after
-- a load or a New Game the friend forgets it all, and so do we. (Returns how many are looked at again.)
function coop8_enemies_our_restart(kind, now)
    if kind ~= "retry" then E.mine, E.recheck = {}, {} return 0 end
    local n = 0
    for id in pairs(E.mine) do E.recheck[id] = { t = now } n = n + 1 end
    return n
end
if not coop8_enemies_jump_hooked then
    coop8_enemies_jump_hooked = true
    for _, mt in ipairs(sdk.find_type_definition("app.SceneTransitionManager"):get_methods()) do
        local n = mt:get_name()
        if n == "requestLoadGameJump" or n == "requestLoadGameJumpCh10" or n == "requestNewGameJump" or n == "requestNewGameJumpCh10" then
            sdk.hook(mt, function(args)
                local h = coop8_enemies_on_jump
                if h then pcall(h, n:find("NewGame") and "new" or "load") end
            end, function(r) return r end)
        end
    end
    for _, r in ipairs({ { "app.GUIPauseMenu", "onRestartDecide" }, { "app.GUIGameOver", "onRestart" },
                         { "app.GUICh10PauseMenu", "onRestartDecide" }, { "app.GUICh10GameOver", "onRestart" } }) do
        local td = sdk.find_type_definition(r[1])
        local mt = td and td:get_method(r[2])
        if mt then
            sdk.hook(mt, function(args)                     -- (void methods; only noted, never skipped)
                local h = coop8_enemies_on_jump
                if h then pcall(h, "retry") end
            end, function(ret) return ret end)
        end
    end
end
-- (audit 2026-12-18, B8) The friend's marks for enemies not out here yet are of their world. Our own load or new game
-- with no friend here brings another world (our own save): kept, a friend long gone killed that save's enemies as
-- they came out. With the friend here the worlds stay one (the host's world, the re-sync), and a Restart is the same
-- world back: kept. Pure.
function coop8_enemies_forget_friend_marks(kind, friend_here)
    return kind ~= "retry" and not friend_here
end
-- What goes with our own jump: what we remember of our world (sent again to a friend who asks, it told the host's old
-- progress to a guest of its older save), and the friend's changes waiting here. Pure.
function coop8_enemies_world_goes(kind, friend_here)
    return kind ~= "retry", coop8_enemies_forget_friend_marks(kind, friend_here)
end
function E.forget_friend_marks(why)
    local n = 0
    for _, k in ipairs({ "pending_kill", "pending_done", "done_copy", "friend_done", "pending_spawn", "spawn_retry", "gave_up", "unseen" }) do
        for id in pairs(E[k]) do E[k][id] = nil n = n + 1 end
    end
    E.said = {}
    log("the friend's marks forgotten (" .. why .. "): " .. n)
end
-- A new run of The Mercenaries (coop8_mercs.lua; review 2026-12-22: none of the jumps above comes with one, and the crates and kills
-- of the last run came along). all: the friends' changes waiting here too, not only what we remember of our own world.
function coop8_enemies_new_run(all)
    if coop8_enemies_gen ~= GEN then return end
    if all then E.forget_friend_marks("a new run") forget_world("theirs") end
    E.mine, E.recheck, E.left_off = {}, {}, {}
    forget_world("mine")
end
local function tell_world_restart(now)
    local j = E.jump
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if (stm and safe(stm.call, stm, "get_isRunningTransition") == true) or not player() then
        E.jump = nil
        if coop8_send_event then coop8_send_event("eworld " .. j.kind) end
        local n = coop8_enemies_our_restart(j.kind, now)
        E.left_off = {}                          -- (those bodies go with it)
        local mine, theirs = coop8_enemies_world_goes(j.kind, coop8_friend_pos ~= nil
            and (coop8_friend_pos(now) ~= nil or (many() and #coop8_friends_here(now) > 0)))
        if theirs then
            E.forget_friend_marks("our " .. j.kind .. " with no friend here")
            forget_world("theirs")
        end
        -- (again a little later: a look at the old world's props can still come in between)
        world_gone(j.kind)
        if mine then forget_world("mine") end
        E.forget_t, E.forget_mine, E.forget_kind = now + 0.6, mine, j.kind
        log("our world restarts (" .. j.kind .. "): the friend's game forgets what it kept of our old one"
            .. (j.kind == "retry" and (", but the kills and finishes waiting there (" .. n .. " of ours looked at again once we're in play)") or ""))
    elseif now - j.t > JUMP_FOR then
        E.jump = nil
    end
end

re.on_frame(function()
    if coop8_enemies_gen ~= GEN then return end
    local now = os.clock()
    if E.forget_t and (now >= E.forget_t or now < E.forget_t - 1) then
        E.forget_t = nil
        world_gone(E.forget_kind)
        if E.forget_mine then forget_world("mine") end
    end
    if E.jump then
        local ok, err = pcall(tell_world_restart, now)
        if not ok then E.jump = nil log("world restart error: " .. tostring(err)) end
    end
    do
        local ok, err = pcall(E.own_pass, now)
        if not ok and now - (E.own_err or -100) > 10 then E.own_err = now log("own pass error: " .. tostring(err)) end
    end
    -- (2026-11-28, profile) The scene scan in validate costs ~0.45 ms in the village (138 spawn points), so it runs
    -- only on a frame where something below will touch an enemy, timed. The puppets are moved before drawing (above),
    -- the event handlers and the snapshot provider validate for themselves.
    local points = now - presence_t >= 0.25 or (now - free_t >= FREE_EVERY and next(E.spawn_retry) ~= nil)      -- (these read E.live)
    if not points and now - poll_t < POLL_EVERY then return end
    local okv, v = pcall(points and validate or confirm, now)
    if not okv then log("validate error: " .. tostring(v)) return end
    if not v then return end
    local ok, err = pcall(poll, now)
    if not ok then log("poll error: " .. tostring(err)) end
    ok, err = pcall(poll_presence, now)
    if not ok then log("presence error: " .. tostring(err)) end
    ok, err = pcall(free_pool_slots, now)
    if not ok then log("pool error: " .. tostring(err)) end
    ok, err = pcall(E.tell_late, now)
    if not ok then log("tell error: " .. tostring(err)) end
end)
if coop8_send_event then pcall(coop8_send_event, "erank " .. coop8_enemy_rank) end
log("loaded (generation " .. GEN .. ")")
