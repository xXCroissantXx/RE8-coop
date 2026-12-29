-- coop8_ghost.lua: village-coop (Resident Evil Village co-op), the friend's body.
-- Ported from Molded Together (RE7, MIT, github.com/xXCroissantXx/Re7-MoldedTogether) coop_dummy.lua, with the
-- spawn recipe from EMV Engine (alphazolam/EMV-Engine, MIT). Findings: coop-anything games/resident-evil-village.
--
-- What it does:
--   * sends our player's state to CoopNet.cs (reframework/data/coopnet_tx.txt, "S <sample>" line, ~30 Hz);
--   * reads friend 1's samples from coopnet_rx.txt ("@S1" block) and replays them 0.15 s behind;
--   * shows the friend as a full-body third-person Ethan (Gold Edition meshes; in first person too, 2026-11-29),
--     animated with Ethan's own walk / jog / crouch clips chosen from the friend's movement.
--
-- Sample line (CoopNet.cs TryParseLine): seq t px py pz qx qy qz qw bank id frame lookYaw lookPitch
--   bank = stance flags (Molded Together's meaning, so CoopNet's test bot works): bit0 crouch, bit1 walk, bit2 bot
--   id   = chapter in the low byte (unknown on RE8 yet: always 1)
--
-- Rules learned in RE8 (NOTES.md): a spawned skinned body must not be drawn before a clip has posed it (black
-- frame); set mesh parts before the first draw (changing them while drawn blacks the frame for a few seconds).

local GEN = (coop8_ghost_gen or 0) + 1     -- reloading this file retires the previous copy's callbacks
coop8_ghost_gen = GEN
-- The previous copy's body is removed first: reloading this script left the old body standing frozen where it was
-- (seen as a second Ethan with its hands down next to the real one, 2026-11-27).
if coop8_ghost_destroy then pcall(coop8_ghost_destroy) end
if coop8_ghost_self_off then pcall(coop8_ghost_self_off) end      -- (and our own character's meshes, third person)

local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg)
    if ref_log then pcall(ref_log.info, "[coop8_ghost] " .. (coop8_slot and coop8_slot > 1 and ("friend " .. coop8_slot .. ": ") or "") .. tostring(msg)) end
end

local DELAY = 0.15         -- seconds behind the friend (Molded Together: 0.15)
local EXTRAP = 0.10        -- longest guess ahead when a packet is late
local HIDE_AFTER = 3.0     -- hide the ghost when nothing arrived for this long
local SEND_HZ = 30
-- Clip choice, from Molded Together's auto_animate (the first port picked a clip every frame from per-frame
-- position deltas and blended over 0.2 frames: the owner saw a very jittery ghost, 2026-11-26).
-- Blend lengths go to the engine as floats: a Lua integer (12) given for the float parameter arrived as no blend at
-- all, so every stand / walk / direction change of the friend's legs jumped 20-46 degrees in one frame (bots
-- 2026-12-01: 21 blended over "12" jumped 20.6, over 12.0 at most 7.7; t_jack_smooth.py).
local BLEND_DIR = 12.0     -- frames to blend between directions of the same stance (Molded Together)
local BLEND_STANCE = 16.0  -- frames to blend stand / walk / jog / crouch changes (Molded Together)
local MIN_HOLD = 0.3       -- s a moving clip plays before a direction change (Molded Together)
-- s the friend keeps to walking before jogging legs change to walking (from walking to jogging: at once): turning round
-- at a jog, the friend's speed dips under the walk line for a moment (their own body plays a jog turn), and the legs
-- went jog, walk, jog within 0.1 s at every turn (t_ghost_smooth.py 2026-12-02: 6 times in 21 s of jogging to and fro)
local STANCE_HOLD = 0.25
local DECIDE_EVERY = 0.1   -- s between clip decisions (Molded Together)
local LOOKAHEAD = 0.10     -- velocity from the buffered samples just ahead of the render time
local MOVE_START, MOVE_STOP = 0.45, 0.2   -- m/s: start and stop at different speeds (no toggling)
local JOG_SPEED = 2.2      -- m/s, only when the sender gave no walk/jog flag (Molded Together: 2.2)
-- m/s each clip's feet move at, at playback rate 1 (the ghost's rate = ground speed / ref, so planted feet
-- don't slide). Walk F/B measured on the ghost 2026-11-26 from planted-toe drift (run 34): F 1.21 (slide 0.02),
-- B ~0.57; walk L (run 37, after the L/R fix): ~1.15 (slide -0.23 at ref 1.0); R assumed the same as L.
-- Jog and crouch: estimates until measured.
local REF = {
    walk = { F = 1.21, B = 0.57, L = 1.15, R = 1.15 },
    jog = { F = 3.2, B = 2.0, L = 2.6, R = 2.6 },
    crouch_walk = { F = 0.9, B = 0.6, L = 0.7, R = 0.7 },
}
local RATE_MIN, RATE_MAX = 0.6, 1.6
-- The player's locomotion is one speed-driven node (clip 1, ch01_1000_General_Move), so walk vs jog can't be read
-- from the clip id: the sender decides from its own ground speed.
local SEND_WALK_BELOW = 2.0
-- Rendered position / facing ease toward the replayed sample (absorbs uneven sample timing); jumps above SNAP_DIST snap.
local POS_TAU, ROT_TAU, SNAP_DIST = 0.06, 0.08, 2.0
local F_CROUCH, F_WALK, F_VALID = 1, 2, 4             -- stance flags in the sample's bank field
local F_SCENE = 8          -- the sender's game is playing a cutscene (2026-11-29; CoopNet's test bot never echoes it)

-- The game's clock (s): this frame's start, the same whenever in the frame it is asked for - the game's own frame
-- times added up (via.Application ElapsedSecond: what the game moves everything by this frame), kept to os.clock
-- (within 30 ms, or put there). The friend's samples carry it, and their body is placed by it. os.clock() itself, in
-- re.on_frame, is read at a moment of the frame that wanders 5-20 ms (re.on_frame comes after the frame's drawing is
-- prepared, bot A 2026-12-02), in 1 ms steps: the friend's body stepped unevenly, frame to frame at half their speed
-- and then 1.4 times it (t_ghost_smooth.py).
local APP_TD, APP = sdk.find_type_definition("via.Application"), sdk.get_native_singleton("via.Application")
local function app_num(m) local ok, v = pcall(sdk.call_native_func, APP, APP_TD, m) if ok then return tonumber(v) end return nil end
local FC = {}
-- One frame on: the last frame's reading prev plus this frame's time el, kept to wall (this frame's start by os.clock)
-- within 30 ms, else drawn 2% of the way toward it. More than 30 ms behind (a hitch): put on the wall. More than 30 ms
-- ahead - after a hitch the game makes the lost time up, ElapsedSecond at its 33.3 ms cap for a few frames - held 30 ms
-- ahead: put back on the wall, it stepped back 5-16 ms (bot A 2026-12-02, 10 times in 6 hitches; t_frame_clock_step).
function coop8_frame_clock_step(prev, el, wall)
    local t = prev + el
    if wall - t > 0.03 then return wall end
    if t - wall > 0.03 then return wall + 0.03 end
    return t + (wall - t) * 0.02
end
-- The moment the friend's body, their pose, their arms and the enemy copies are drawn at (v0.5.8): the game's own time,
-- as the frame clock, but let fall behind the wall by a stall the game makes up. After a stall the game makes the lost
-- time up over the next frames - ElapsedSecond at its 33.3 ms cap until its time has caught up with the wall's - for
-- stalls of up to 0.78 s, and drops it from about 0.8 s (bot A 2026-12-02: 0.82 s and over, ElapsedSecond ~17 ms, never
-- made up). The frame clock is put on the wall at a stall: by it they jumped ahead by the stall in one frame (0.37 m at
-- a jog for 76 ms) while the world moved 33 ms, then went at half the world's speed while the game made the time up. By
-- this clock they go on with the world, and jump only when the game drops the time - the friend went on meanwhile
-- (t_draw_clock_step). The game makes time up only over frames shorter than its cap: with longer ones (a slow PC, under
-- 30 fps) its time falls behind the wall's for good - ElapsedSecond at the cap, the time owed dropped at ~0.8 s (bot A,
-- frames of ~49 ms for 6 s: twice) - and the moment, kept with it, jumped 0.8 s each time; there it keeps up with the
-- wall instead.
-- One frame on: prev plus el; more than DRAW_BEHIND behind wall: on the wall; more than 30 ms ahead: held 30 ms ahead;
-- while the game is making time up (el more than 1 ms over wall_step, the wall's own step): prev plus el. Else plus
-- the time the game loses this frame, wall_step - el, if over 0: all of it while the game drops time (el more than 1 ms
-- under both its cap and wall_step: after dropping what it owed it moves the world 1/60 s a frame for ~10 frames,
-- whatever they take - by the median below alone the moment went at ~0.55 of the wall for the first 3-4 of them); at a
-- capped el (a stall the game may make up) at most what it usually loses, the median of wall_step - el over the last
-- DRAW_N frames (the median alone, kept up after the frames got short again, took a step 34 ms past them). Then drawn
-- toward the wall: while the game can make time up (the median wall step 5 ms or more under its cap) 2% of the way, at
-- most 4% of el; while it can't, 5%, at most 25% of el. st: the caller's table, kept from frame to frame.
local DRAW_BEHIND, DRAW_N, GAME_CAP = 0.8, 9, 1 / 30
local function median_of(t, tmp)
    local n = #t
    for i = 1, n do tmp[i] = t[i] end
    for i = #tmp, n + 1, -1 do tmp[i] = nil end
    table.sort(tmp)
    return tmp[n // 2 + 1]
end
function coop8_draw_clock_step(prev, el, wall, wall_step, st)
    st.k = (st.k or 0) % DRAW_N + 1
    st.loss, st.ws, st.tmp = st.loss or {}, st.ws or {}, st.tmp or {}
    st.loss[st.k], st.ws[st.k] = wall_step - el, wall_step
    local d = prev + el
    local gap = wall - d
    if gap > DRAW_BEHIND then return wall end
    if gap < -0.03 then return wall + 0.03 end
    if el > wall_step + 0.001 then return d end
    local loss = wall_step - el
    if not (el < GAME_CAP - 0.001 and loss > 0.001) then loss = math.min(loss, median_of(st.loss, st.tmp)) end
    loss = math.min(loss, gap)
    if loss > 0 then d, gap = d + loss, gap - loss end
    if GAME_CAP - median_of(st.ws, st.tmp) >= 0.005 then
        return d + math.max(-0.04 * el, math.min(0.04 * el, 0.02 * gap))
    end
    return d + math.max(-0.04 * el, math.min(0.25 * el, 0.05 * gap))
end
-- A game slower than real time (owner 2026-12-05: "the first person player is still faster than the third person"):
-- the engine moves its world at most 33.3 ms a frame and drops a stall of 0.8 s or more, so under 30 fps, or with long
-- stalls, everything in that game - its player too - goes slower than real time, while the friend's body keeps the
-- friend's real pace. On the bots both modes kept the same pace (x_pace3: sprint 4.18 / 4.15 m/s, walk 2.64 / 2.65,
-- diagonals and a 90 deg camera turn alike) and the same scripted moves took the same real time in both players' games
-- (within 2%), so this game's own steps and the wall's are added up (a freeze over 2 s - a load, the window left - not
-- counted; paused, the game's step is the wall's) and a 30 s window ending under 95% of real time is logged.
-- acc: the caller's table; el: the game's step; wall_step: the wall's. Returns share (0-1), fps when a window ends
-- slow, else nil (t_slow_game).
function coop8_slow_game_step(acc, el, wall_step)
    if wall_step > 2.0 or wall_step <= 0 then return nil end
    acc.g, acc.w, acc.n = (acc.g or 0) + el, (acc.w or 0) + wall_step, (acc.n or 0) + 1
    if acc.w < 30 then return nil end
    local share, fps = acc.g / acc.w, acc.n / acc.w
    acc.g, acc.w, acc.n = 0, 0, 0
    if share < 0.95 then return share, fps end
    return nil
end
-- both, this frame's (the first call in a frame reads the game's numbers)
local function frame_clocks()
    local n = app_num("get_FrameCount()")
    if n == nil then local w = os.clock() return w, w end
    if n ~= FC.n then
        local w = os.clock() - (app_num("get_CurrentElapsedTimeMillisecond()") or 0) / 1000   -- this frame's start, by os.clock
        local t, d = w, w
        if FC.t and n == FC.n + 1 then
            local el = app_num("get_ElapsedSecond()")
            t = coop8_frame_clock_step(FC.t, el or 0, w)
            d = el and coop8_draw_clock_step(FC.d, el, w, w - FC.w, FC.ds) or t
            FC.slow = FC.slow or {}
            local share, fps
            if el then share, fps = coop8_slow_game_step(FC.slow, el, w - FC.w) end
            if share then
                log(string.format("this game ran at %d%% of real time over the last 30 s (%.0f fps): everything here, "
                    .. "our player too, went that much slower than in the friend's game", math.floor(share * 100 + 0.5), fps))
            end
        else FC.ds = {} end
        FC.n, FC.t, FC.d, FC.w = n, t, d, w
    end
    return FC.t, FC.d
end
function coop8_frame_clock() return (frame_clocks()) end
function coop8_draw_clock() local _, d = frame_clocks() return d end
-- (audit 2026-12-18) a callback of the game's update, guarded whole: REFramework doesn't log their errors, and code
-- before a callback's own pcall could throw unseen. The first error of each is said once. (Globals: this chunk is at
-- Lua's 200-local limit.)
coop8_guard_errs = coop8_guard_errs or {}
-- whether an error is new at its place (another text than the last one there): for errors that would come back every
-- frame (audit 2026-12-18)
coop8_err_last = coop8_err_last or {}
function coop8_err_new(place, err)
    local t = tostring(err)
    if coop8_err_last[place] == t then return false end
    coop8_err_last[place] = t
    return true
end
function coop8_guard(name, f)
    return function(...)
        local ok, err = pcall(f, ...)
        if not ok and not coop8_guard_errs[name] then
            coop8_guard_errs[name] = tostring(err)
            log(name .. " error: " .. tostring(err))
        end
    end
end
re.on_pre_application_entry("UpdateBehavior", coop8_guard("frame clock", function() if coop8_ghost_gen == GEN then frame_clocks() end end))

-- Clips in Ethan's third-person bank (ch01_1000_Hands, bank 0), listed in game 2026-11-26 (coop8_motions.txt).
local CLIP = {
    stand = 10,
    walk = { F = 22, B = 20, R = 21, L = 23 },
    jog = { F = 27, B = 25, R = 26, L = 28 },
    crouch = 12,
    crouch_walk = { F = 42, B = 40, R = 41, L = 43 },
}
local CROUCH_IDS = { [12] = true, [13] = true, [7] = true, [40] = true, [41] = true, [42] = true, [43] = true,
    [45] = true, [46] = true, [47] = true, [48] = true, [92] = true, [93] = true, [2307] = true, [2308] = true }
local WALK_IDS = { [20] = true, [21] = true, [22] = true, [23] = true, [30] = true, [31] = true, [32] = true, [33] = true,
    [2303] = true, [9003] = true, [9010] = true, [9011] = true, [9012] = true, [9013] = true,
    [9020] = true, [9021] = true, [9022] = true, [9023] = true }

local TPS = "_GE/Character/Ch/ch01/1200/"
local PARTS = {   -- root first; the others follow its joints (SameJointsConstraint)
    { "coop8_friend", "1201/ch01_1201_UpperBody" },
    { "coop8_friend_Legs", "1202/ch01_1202_LowerBody" },
    { "coop8_friend_HandR", "1250/ch01_1250_Rhand" },
    { "coop8_friend_HandL", "1260/ch01_1260_LHand" },
    { "coop8_friend_Face", "1220/ch01_1220_Face" },
    { "coop8_friend_Hair", "1240/ch01_1240_Hair" },
}

-- Characters (2026-11-30, owner: "add a character selector in like how re7 had"; cut down the same day: "lets just have
-- chris and all of his outfits, rose from the dlc and hesienberg ... rigged correctly for animation ... if they have
-- physics objects attached to the model those work properly"). Each player picks who the other sees them as (the co-op
-- menus' "Your character", coop8_menu.lua); the pick goes over as "look <key>" and the friend's body is built from that
-- character's own meshes: its first mesh is the animated root, so the character keeps its own skeleton (its own
-- proportions, its own hair / jacket / coat bones) and Ethan's clips drive the joints it shares with him; its other
-- meshes follow the root's joints (SameJointsConstraint). Before (v0.4.4) the meshes followed Ethan's skeleton, and a
-- joint with the same name as one of Ethan's took Ethan's place: Rose's jacket and hair were pulled to his.
-- Found on bot B 2026-11-30 (dev/bottest/snip/_lookrig.lua, _chainscan.lua, _chainmeasure.lua):
--   chain    the root's via.motion.Chain (each character's own: Chris's and Heisenberg's hair, Rose's jacket, hair and
--            hood); part_chain[i] one on part i. The coats are GPU cloth in the game, whose asset a script can't set:
--            Moreau's coat chain from the game's model gallery drives their coat_N_2..4 bones (16-47 degrees on a turn),
--            and the body's same bones take its turns before drawing (coat.apply: the coat part follows the body's)
--   jcns     constraint files besides the common twist and muscle ones (the game's player has those three layers)
--   facial   { part, bank }: that part plays the character's own facial idle clip (the bank's FacialBasic list,
--            clip 0: blinks, eyelids moving 26-29 degrees). Heisenberg has none (his facial bank holds only his
--            cutscenes' lists): his face stays still, behind his dark glasses
--   lift     m the root stands above the friend's place: Ethan's clips put the hip at Ethan's height, so a character
--            with longer legs stood in the floor (the ankles' height in the stand clip against the bind pose)
--   scale    the root's scale: each character as tall as Ethan, so his clips' hands land where his do (playtest
--            2026-12-19: Heisenberg's hands missed drawers and the sink's tap; bots, Ethan's stand clip: heads 1.676 m
--            Chris, 1.649 Heisenberg, 1.593 Ethan, 1.542 Rose; right hands +6.6, +7.6, 0, -8.1 cm). scale and lift
--            are solved from the joints' heights over the root (head h, feet f) against Ethan's (H 1.593, F 0.113):
--            scale = (H - F) / (h - f), lift = F - f * scale (t_look_height.py)
--   flare    { bone, degrees }: a coat on a chain doesn't drape over what is under it as the game's cloth does (Chris's
--            holster showed through his coat, owner 2026-11-30): each strand's coat_N_<bone> is turned outward from the
--            hip by that much before drawing (8 degrees covered it on bot B; 14 flared the coat too wide)
--   hair     { part, { r, g, b }, { variable = value } }: that part's hair materials get this colour and these float
--            values (tint_hair). Rose's and Heisenberg's hair materials have no colour of their own (BaseColor 1, 1, 1;
--            Ethan's and Chris's carry theirs): the game colours them where it builds them, and built from the files
--            they drew pale, white-blond strands (owner 2026-11-30: "roses hair is messed up for her model"). Rose's is
--            blonde, Heisenberg's dark brown. Rose's hair texture is also faint: at her material's own cut-off
--            (DissolveThreshold 0.45) most of each strand was cut away and her hair drew as a thin see-through net,
--            front and back (owner 2026-12-01: "roses hair is still messed up"); at 0.15 it draws full strands (bots
--            2026-12-02; ray tracing, the dither range and the game's mesh flags changed nothing)
--   (guns)   none: a character holds its player's real guns, in hand and stowed on the back (coop8_weapons.lua;
--            owner 2026-11-30: "he is using his weapon kits not the guns I actually have"; v0.4.5 to v0.5.1 drew the
--            character's own weapons of the same kind instead)
--   bank     the character's own third-person motion bank (owner 2026-11-30, Ethan's aiming and knife clipped through
--            Chris's body: "use their own animations"): the same clip ids as Ethan's (stand 10, walk 20-23, jog 25-28,
--            crouch 12 and 40-43 by name in all three, bots 2026-11-30) and the same weapon bank types (knife 30,
--            handgun 100, shotgun 115, machinegun 120...); bank_types = those it has. For any other type the body
--            plays Ethan's bank (use_bank_for). Heisenberg's (Mercenaries) bank is first-person arms: he keeps Ethan's
--   hold     { type, list }: with that weapon type in hand and not aimed or swung - the arms' plain poses, ReadyStart
--            to SprintEnd, 2000-2036 - the arms play Ethan's third-person clips from that list (what the player sees
--            themselves do in third person) instead of the character's own. Chris's own knife idle is his fighting
--            guard, both fists up at the chest (owner 2026-12-05, from the friend's video: "my character is always in a
--            fighting stance when he has the knife out"; bots: his left hand 1.40 m up, the player's own 0.90); his
--            aim and slashes stay his own (bank, above). The list goes in the body's second DynamicMotionBank, bank id
--            HOLD_BANK (arms_bank)
--   real     { scale, lift } in The Mercenaries, where no clip has to meet the story's drawers and taps (owner 2026-12-22:
--            "shouldn't Heisenberg be a bit taller for the mercenaries mode using his actual model"): coop8_look_size
--   lobby    { bank, id, clip, scale, lift } how the lobby's body stands, when not in Ethan's stand (coop8_stage.lua). Lady
--            Dimitrescu's claws have joints only her own clips move: in Ethan's they stuck out 0.6 m, through her dress
--            (owner 2026-12-22). Her own idle is clip 0 of bank 21
--   group / short   the menu page the character is on (Chris's outfits) and its name there
local GALLERY_COAT = "character/ch/prefab/gallery/ch04_0000/ch04_0001.chain"
local CHRIS_BANK = "_ge/character/ch/animation/ch01_1000/motbank/ch01_2100bank.motbank"
local CHRIS_BANK_TYPES = { [0] = true, [1] = true, [30] = true, [100] = true, [101] = true, [102] = true, [115] = true, [120] = true,
    [150] = true, [200] = true, [220] = true, [230] = true, [260] = true, [300] = true, [400] = true }
local CHRIS_HOLD = { type = 30, list = "_GE/Character/Ch/Animation/ch01_1000/motlist/ch01_1000_Knife.motlist" }
COOP8_LOOKS = {
    { key = "ethan", name = "Ethan" },
    { key = "chris_coat", name = "Chris (coat)", group = "Chris", short = "Coat", dir = "character/ch/ch09/3000/",
      parts = { "3000/ch09_3000_body", "3001/ch09_3001_gpucloth", "3020/ch09_3020_face", "3030/ch09_3030_eyes", "3040/ch09_3040_hair" },
      chain = "character/ch/ch09/3000/3000/ch09_3000.chain", part_chain = { [2] = GALLERY_COAT }, flare = { 1, 8 },
      facial = { 3, "character/ch/animation/ch09_3000/motbank/ch09_3000_facial.motbank" }, lift = 0.0621, scale = 0.9433,
      bank = CHRIS_BANK, bank_types = CHRIS_BANK_TYPES, hold = CHRIS_HOLD },
    -- (his eyes: the coat's; the tactical gear's own folder has none, and he had none, owner 2026-11-30)
    { key = "chris_gear", name = "Chris (tactical gear)", group = "Chris", short = "Tactical gear", dir = "character/ch/ch09/",
      parts = { "3200/3200/ch09_3200_body", "3200/3220/ch09_3220_face", "3000/3030/ch09_3030_eyes", "3200/3240/ch09_3240_hair" },
      facial = { 2, "character/ch/animation/ch09_3000/motbank/ch09_3000_facial.motbank" }, lift = 0.0621, scale = 0.9433,
      bank = CHRIS_BANK, bank_types = CHRIS_BANK_TYPES, hold = CHRIS_HOLD },
    { key = "chris_nv", name = "Chris (night vision)", group = "Chris", short = "Night vision", dir = "_ge/character/ch/ch01/2100/",
      parts = { "2101/ch01_2101_upperbody", "2102/ch01_2102_lowerbody", "2120/ch01_2120_head", "2140/ch01_2140_hair",
          "2150/ch01_2150_rhand", "2160/ch01_2160_lhand", "2180/ch01_2180_nightvision" },
      chain = "_ge/character/ch/ch01/2100/2100/ch01_2100.chain", jcns = { "character/ch/ch01/0000/ch01_0000.jcns" },
      facial = { 3, "_ge/character/ch/animation/ch01_2100/motbank/ch01_2000_facial.motbank" }, lift = 0,
      bank = CHRIS_BANK, bank_types = CHRIS_BANK_TYPES, hold = CHRIS_HOLD },
    { key = "rose", name = "Rose", dir = "_ge/character/ch/ch01/6000/",
      parts = { "6000/ch01_6000_body", "6001/ch01_6001_jacket", "6004/ch01_6004_slingbelt", "6020/ch01_6020_rose_face",
          "6030/ch01_6030_rose_eyes", "6040/ch01_6040_hair", "6050/ch01_6050_hand_r", "6060/ch01_6060_hand_l" },
      chain = "_ge/character/ch/ch01/6000/6000/ch01_6000_player.chain", jcns = { "_ge/character/ch/ch01/6000/6000/ch01_6000.jcns" },
      facial = { 4, "_ge/character/ch/animation/ch01_6000/motbank/ch01_6000_facial.motbank" }, lift = -0.0084, scale = 1.0200,
      hair = { 6, { 0.70, 0.53, 0.36 }, { DissolveThreshold = 0.15 } },
      bank = "_ge/character/ch/animation/ch01_6000/motbank/ch01_6000bank.motbank", bank_types = { [0] = true, [100] = true, [115] = true, [200] = true } },
    { key = "heisenberg", name = "Heisenberg", dir = "character/ch/ch03/5000/",
      parts = { "5000/ch03_5000_body", "5001/ch03_5001_gpucloth", "5020/ch03_5020_face", "5030/ch03_5030_eyes",
          "5040/ch03_5040_hair", "5050/ch03_5050_glasses" },
      chain = "character/ch/ch03/5000/5040/ch03_5040.chain", part_chain = { [2] = GALLERY_COAT }, lift = 0.0637, scale = 0.9667,
      real = { scale = 1.0, lift = 0.0659 },
      hair = { 5, { 0.30, 0.22, 0.16 } } },
    -- (mode: only The Mercenaries' own list offers her, 2026-12-22. Not as tall as Ethan like the others: 2.2 m at the head, still the
    -- tallest by far; tall: m over her feet a name stands, above the hat)
    { key = "dimitrescu", name = "Lady Dimitrescu", mode = true, dir = "character/ch/ch02/1000/",
      parts = { "1000/ch02_1000_body", "1001/ch02_1001_gpucloth", "1020/ch02_1020_face", "1030/ch02_1030_eyes", "1040/ch02_1040_hair" },
      chain = "character/ch/ch02/1000/1040/ch02_1040.chain", lift = 0.521, scale = 0.85, tall = 2.27,
      lobby = { bank = "character/ch/animation/ch02_1000/motbank/ch02_1000.motbank", id = 21, clip = 0, scale = 0.75, lift = 0.0 } },
}
-- how big character c is drawn -> scale, lift. mode: in The Mercenaries
function coop8_look_size(c, mode)
    local s = mode and c and c.real or c
    return s and s.scale or 1.0, s and s.lift or 0
end
-- the character with this key; Ethan for nil or a key this version doesn't know (a newer version's character)
function coop8_look_by_key(key)
    for _, c in ipairs(COOP8_LOOKS) do if c.key == key then return c end end
    return COOP8_LOOKS[1]
end

-- Our player ------------------------------------------------------------------------------------------------
-- At the title screen and the main menu the game's player is the menu's own Ethan (pl9000 in the MainMenu folder;
-- found 2026-11-29): that is not play. Before, the mod sent the menu Ethan's place to the friend and handled the
-- friend's events there. Looked up again when the player object changes, and once a second.
local menu_pl = { addr = nil, t = -100, v = false }
function coop8_menu_player(go)
    local a = go and safe(go.get_address, go)
    if not a then return false end
    local now = os.clock()
    if menu_pl.addr ~= a or now - menu_pl.t > 1.0 or now < menu_pl.t then
        local f = safe(go.call, go, "get_Folder")
        local path = f and safe(f.call, f, "get_Path")
        menu_pl.addr, menu_pl.t, menu_pl.v = a, now, (type(path) == "string" and path:find("^MainMenu") ~= nil)
    end
    return menu_pl.v
end
-- A New Game of the player's own? Only from the main menu: in play the story itself goes on with the same call (from the
-- prologue to Chapter 2_1: SceneTransitionManager.requestNewGameJump, bots 2026-12-16; the guest's game then took the host's
-- world for its own, and the next checkpoint would have gone into the guest's own autosave).
function coop8_own_new_game()
    if coop8_lobby_auto_new_t and os.clock() - coop8_lobby_auto_new_t < 5 and os.clock() >= coop8_lobby_auto_new_t then return true end
    if coop8_rose_menu and coop8_rose_menu() then return true end       -- (the expansion's menu has no player)
    local props = safe(sdk.get_managed_singleton, "app.PropsManager")
    local pl = props and safe(props.get_field, props, "<Player>k__BackingField")
    return pl ~= nil and coop8_menu_player(pl) == true
end
local function get_player()
    local props = safe(sdk.get_managed_singleton, "app.PropsManager")
    local p = props and safe(props.get_field, props, "<Player>k__BackingField")
    if p and coop8_menu_player(p) then return nil end
    return p
end
local function mesh_path(m) return safe(function() return m:call("getMesh"):call("get_ResourcePath") end) end
local function player_is_tps(p)
    local m = safe(p.call, p, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local path = m and mesh_path(m)
    return path ~= nil and path:find(TPS, 1, true) ~= nil
end
local function meshes_of(root_go)
    local t = {}
    local function visit(go, depth)
        if depth > 3 then return end
        local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        local p = m and mesh_path(m)
        if p then t[p] = m end
        local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
        while ch do
            local cg = safe(ch.call, ch, "get_GameObject"); if cg then visit(cg, depth + 1) end
            ch = safe(ch.call, ch, "get_Next")
        end
    end
    visit(root_go, 0)
    return t
end

-- Ghost body ------------------------------------------------------------------------------------------------
local G = { objs = {}, state = "none" }   -- none -> building -> waiting_clip -> ready (shown or hidden)
G.friend_parts = nil        -- the friend's own body's mesh parts ("gparts"), kept across rebuilds
-- The friend's character (see COOP8_LOOKS): key = their pick (kept across rebuilds), ready = a character whose files
-- are loaded (the body is built as it), res = the character's files asked for (kept while it is the pick, so a body
-- built again after a load is that character at once), failed = a pick whose files never loaded here (the body stays
-- Ethan until another pick). G.look_key = the character the body is built as ("ethan": Ethan's own meshes).
local LOOK = { key = "ethan", res = {} }

local function destroy_ghost()
    for _, go in ipairs(G.objs) do if coop8_alive(go) then pcall(go.call, go, "destroy", go) end end   -- (a load took the others)
    G.objs, G.root, G.rtr, G.motion, G.layer, G.cur_clip = {}, nil, nil, nil, nil, nil
    -- the legs' clip memory goes with the body: kept, a body built again jogged on for STANCE_HOLD while the friend
    -- walked, and took its first clip as a change of direction (review 2026-12-02, t_ghost_rebuild_stance)
    G.stance, G.walk_t = nil, nil
    G.state, G.shown, G.look_key, G.lift, G.face, G.flare, G.hair = "none", false, nil, 0, nil, nil, nil
    G.banks, G.bank_types, G.bank_kind, G.hold, G.hold_wait = nil, nil, nil, nil, nil
end
coop8_ghost_destroy = function() coop8_each_friend(destroy_ghost) end
-- Is the body still there? One that went with its folder (a load, an area let go of) is forgotten, and built again in
-- play: before, it was called on for good and the friend stayed invisible (review 2026-12-21).
function coop8_ghost_there()
    if not G.root then return false end
    if coop8_alive(G.root) then return true end
    log("the friend's body went away with its folder: built again")
    destroy_ghost()
    return false
end
-- For coop8_weapons.lua: the friend's body (root object) and whether it is shown right now.
-- (playtest 2026-12-19) The friend's body is built only once our game is settled in play: built while the friend's
-- game was still loading the host's New Game, its standing clip never bound and it stayed hidden for 30 s. In every
-- log (both bots, both players) a clip binds in the frame it is asked or never: a body still unbound after
-- BIND_GIVEUP s is built again (it bound at once the second time), not after 30 s.
coop8_ghost_BIND_GIVEUP = 5
function coop8_ghost_build_ok(samples, settled) return (samples or 0) > 0 and settled == true end
function coop8_ghost_bind_giveup(t_build, now)
    return t_build ~= nil and now >= t_build and now - t_build > coop8_ghost_BIND_GIVEUP
end
function coop8_ghost_body()
    if coop8_ghost_gen ~= GEN or not coop8_alive(G.root) then return nil, false end
    return G.root, G.shown == true
end
-- For coop8_marker.lua: where the friend's body stands as drawn (its smoothed place) and its head joint's position,
-- only while the body shows and was placed this moment; else nil (the marker then uses the friend's last sample: a
-- body hidden by the setting keeps its last place, review 2026-11-30).
function coop8_ghost_where()
    if coop8_ghost_gen ~= GEN then return nil, nil end
    local S = G.smooth
    local d = coop8_draw_clock()
    if not (G.shown and S and S.t and d - S.t < 0.25 and d >= S.t - 0.05) then return nil, nil end
    local head = nil
    if G.rtr then
        local j = safe(G.rtr.call, G.rtr, "getJointByName", "Head")
        head = j and safe(j.call, j, "get_Position")
    end
    return S and { x = S.x, y = S.y, z = S.z } or nil, head
end
-- For coop8_marker.lua: the friend's character (their pick, COOP8_LOOKS key)
function coop8_ghost_friend_look() return LOOK.key end

local function set_drawn(on)
    if G.shown == on then return end
    for _, go in ipairs(G.objs) do pcall(go.call, go, "set_DrawSelf", on) end
    G.shown = on
end

-- First person (2026-11-29): our player is then the first-person Ethan (Character/Ch/ch01/0000, bank ch01_0000Bank)
-- and has none of the third-person body's animation assets, so the friend's body loads them by path (the Gold
-- Edition files are there in either mode). Paths read from the third-person player in game.
local TPS_ASSETS = {
    bank = { "via.motion.MotionBankResource", "via.motion.MotionBankResourceHolder",
        "_GE/Character/Ch/Animation/ch01_1000/motbank/ch01_1000Bank.motbank" },
    jmap = { "via.motion.JointMapResource", "via.motion.JointMapResourceHolder",
        "_GE/Character/Ch/Animation/ch01_1000/pl0000_JointMap.jmap" },
    chain = { "via.motion.ChainResource", "via.motion.ChainResourceHolder", "_GE/Character/Ch/ch01/1200/1200/ch01_1200.chain" },
}
local function tps_asset(kind)
    local a = TPS_ASSETS[kind]
    local r = safe(sdk.create_resource, a[1], a[3])
    if not r then log("couldn't load " .. a[3]) return nil end
    r:add_ref()
    local h = safe(r.create_holder, r, a[2])
    if h then h:add_ref() end
    return h
end

local function holders(path)
    local r = sdk.create_resource("via.render.MeshResource", path .. ".mesh"); r:add_ref()
    local h = r:create_holder("via.render.MeshResourceHolder"); h:add_ref()
    local mr = sdk.create_resource("via.render.MeshMaterialResource", path .. ".mdf2"); mr:add_ref()
    local mh = mr:create_holder("via.render.MeshMaterialResourceHolder"); mh:add_ref()
    return h, mh
end
local function add(go, tn)
    local c = go:call("createComponent(System.Type)", sdk.typeof(tn))
    if not c then return nil end
    c = c:add_ref(); safe(c.call, c, ".ctor()")
    return c
end
-- Mesh parts (playtest 2026-11-29: the friend, in first person, saw the owner's hood poking through the jacket).
-- Third-person Ethan has some parts of his meshes switched off (bot A in third person, Chapter2_2: UpperBody 3, 4,
-- 6, 10; LowerBody 4, 5, 6; LHand 0, 2, 3 - the left hand's follow the story). The body was copying them from our own
-- player, which a first-person game doesn't have, so it showed every part. Now a third-person game sends its body's
-- parts ("gparts"), and the friend's body takes them; failing that, our own third-person player's; failing that,
-- those read on bot A. (Changing parts on the shown body didn't black the frame in RE8, bot B 2026-11-29.)
--   gparts <key>:<off parts>,... ...      key = the mesh's number (1201 = ch01_1201_UpperBody), e.g. "1201:3,4,6,10 1220:"
local PART_SPAN = 64       -- parts looked at per mesh (getPartsEnableCount says 256, a capacity; Ethan's are below 11)
local PARTS_FALLBACK = { ["1201"] = { 3, 4, 6, 10 }, ["1202"] = { 4, 5, 6 }, ["1260"] = { 0, 2, 3 } }
local function mesh_key(path) return path and path:match("/(%d%d%d%d)/ch01_%d+_[^/]+%.mesh$") end
function coop8_ghost_parts_format(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
        local l = {}
        for _, i in ipairs(t[k]) do l[#l + 1] = tostring(i) end
        out[#out + 1] = k .. ":" .. table.concat(l, ",")
    end
    return table.concat(out, " ")
end
function coop8_ghost_parts_parse(s)
    local t = {}
    for k, l in tostring(s):gmatch("(%d+):([%d,]*)") do
        local off = {}
        for i in l:gmatch("%d+") do off[#off + 1] = tonumber(i) end
        t[k] = off
    end
    return t
end
-- our player's own third-person body: its parts that are off, per mesh key (nil in first person)
local function own_parts(player)
    if not player_is_tps(player) then return nil end
    local t = {}
    for path, m in pairs(meshes_of(player)) do
        local key = path:find(TPS, 1, true) and mesh_key(path)     -- (not our own character's parts on our player)
        if key then
            local off = {}
            for i = 0, PART_SPAN - 1 do if safe(m.call, m, "getPartsEnable", i) == false then off[#off + 1] = i end end
            t[key] = off
        end
    end
    return t
end
local function apply_off(m, off)
    local set = {}
    for _, i in ipairs(off) do set[i] = true end
    for i = 0, PART_SPAN - 1 do
        local want = not set[i]
        if safe(m.call, m, "getPartsEnable", i) ~= want then safe(m.call, m, "setPartsEnable", i, want) end
    end
end
local function sync_parts(player)
    if G.look_key and G.look_key ~= "ethan" then return end      -- Ethan's own meshes only
    local real = meshes_of(player)
    for _, go in ipairs(G.objs) do
        local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        local path = m and mesh_path(m)
        local key = mesh_key(path)
        local src = path and real[path]
        if key and G.friend_parts and G.friend_parts[key] then
            apply_off(m, G.friend_parts[key])
        elseif src then
            for _, kind in ipairs({ "Parts", "Materials" }) do
                for i = 0, 255 do
                    local want = safe(src.call, src, "get" .. kind .. "Enable", i)
                    if want == nil then break end
                    if safe(m.call, m, "get" .. kind .. "Enable", i) ~= want then safe(m.call, m, "set" .. kind .. "Enable", i, want) end
                end
            end
        elseif key then
            apply_off(m, PARTS_FALLBACK[key] or {})
        end
    end
end

-- The joint constraints the game's third-person player has (bot A 2026-11-30, three layers): the arms' and legs'
-- twist joints, its own file and the muscle joints. The friend's body had the component with no layers (v0.4.4), so
-- its twist and muscle joints never moved with the arms (a raised arm folded the sleeve and the shoulder).
local JC_TWIST = "Character/Ch/common/jointConstraints/human_joints_twist.jcns"
local JC_MUSCLE = "Character/Ch/common/jointConstraints/muscle_joints_default.jcns"
local JC_ETHAN = "Character/Ch/ch01/0000/ch01_0000.jcns"
local function file_holder(rtype, htype, path)
    local r = safe(sdk.create_resource, rtype, path)
    if not r then log("couldn't load " .. path) return nil end
    r:add_ref()
    local h = safe(r.create_holder, r, htype)
    if h then h:add_ref() end
    return h
end
-- A character's plain weapon poses (COOP8_LOOKS hold): Ethan's list for that weapon, loaded by path (as an event's,
-- put_list), in a DynamicMotionBank of its own as bank id HOLD_BANK, type 0 (found under any weapon's type). The list's
-- holder is made once and kept for good (add_ref_permanent; the resource has no such method): with add_ref,
-- REFramework let it go within a second of the first body built with it (its count 1 -> 0; two add_refs went as
-- quickly), the holder went with that body, and every body built after it had an empty list - the character's own
-- guard again (bots 2026-12-05)
local HOLD_BANK = 903
local HOLD_LISTS = {}
local function hold_bank(path)
    local h = HOLD_LISTS[path]
    if not h then
        local r = safe(sdk.create_resource, "via.motion.MotionListResource", path)
        if not r then log("couldn't load " .. path) return nil end
        r:add_ref()
        h = safe(r.create_holder, r, "via.motion.MotionListResourceHolder")
        if not h then return nil end
        h:add_ref_permanent()
        HOLD_LISTS[path] = h
    end
    local db = sdk.create_instance("via.motion.DynamicMotionBank")
    if not db then return nil end
    db = db:add_ref()
    safe(db.call, db, ".ctor")
    safe(db.call, db, "set_MotionList", h)
    safe(db.call, db, "set_OverwriteBankID", true)
    safe(db.call, db, "set_BankID", HOLD_BANK)
    safe(db.call, db, "set_OverwriteBankType", true)
    safe(db.call, db, "set_BankType", 0)
    return db
end
local function add_chain(go, holder)
    local c = holder and add(go, "via.motion.Chain")
    if c then safe(holder.add_ref, holder); safe(c.call, c, "set_ChainAsset", holder) end
    return c
end
local function add_constraints(go, files)
    local jc = add(go, "via.motion.JointConstraints")
    if not jc then return end
    local layers = {}
    for _, p in ipairs(files) do
        local h = file_holder("via.motion.JointConstraintsResource", "via.motion.JointConstraintsResourceHolder", p)
        local l = h and sdk.create_instance("via.motion.JointConstraintsLayer")
        if l then
            l = l:add_ref(); safe(l.call, l, ".ctor")
            safe(l.call, l, "set_JointConstraintsAsset", h)
            layers[#layers + 1] = l
        end
    end
    safe(jc.call, jc, "setLayerCount", #layers)
    for i, l in ipairs(layers) do safe(jc.call, jc, "setLayer", i - 1, l) end
end

-- The friend's character's files (see COOP8_LOOKS). Found on bot B 2026-11-30:
--   * a file the game hasn't loaded yet loads in the background once asked for (most in under 0.5 s), and a mesh set
--     before its file has loaded never gets its joints: so the files are asked for first, and the body is built as the
--     character once a fresh object with each mesh gets its joints (looked at 4 times a second, LOOK_WAIT s at most);
--   * asking for a few thousand files at once (a probe of every spelling) stalled the game's loader for good: the next
--     teleport faded out to "AsyncLoad Wait" and never came back. Only the picked character's files are asked for.
local LOOK_WAIT = 10
local function release_look_files()
    for _, r in ipairs(LOOK.res) do pcall(r.release, r) end
    LOOK.res, LOOK.res_key, LOOK.loaded_key = {}, nil, nil
end
local function ask_look_files(c)
    release_look_files()
    local function ask(rtype, path)
        local r = safe(sdk.create_resource, rtype, path)
        if r then pcall(r.add_ref, r) LOOK.res[#LOOK.res + 1] = r end
    end
    for _, p in ipairs(c.parts) do
        ask("via.render.MeshResource", c.dir .. p .. ".mesh")
        ask("via.render.MeshMaterialResource", c.dir .. p .. ".mdf2")
    end
    if c.chain then ask("via.motion.ChainResource", c.chain) end
    for _, p in pairs(c.part_chain or {}) do ask("via.motion.ChainResource", p) end
    for _, p in ipairs(c.jcns or {}) do ask("via.motion.JointConstraintsResource", p) end
    if c.facial then ask("via.motion.MotionBankResource", c.facial[2]) end
    if c.bank then ask("via.motion.MotionBankResource", c.bank) end
    LOOK.res_key = c.key
end
-- (nil when the engine refuses, said once per error: unprotected, a refusal here threw out of the pick's probe every
-- frame, and the friend's body never changed again for any pick, bot B 2026-11-30)
local go_create, new_err = nil, nil
local function new_object(name, folder)
    go_create = go_create or sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local ok, go = pcall(go_create.call, go_create, nil, name, folder)
    if not ok then
        if new_err ~= tostring(go) then new_err = tostring(go) log("couldn't make " .. name .. ": " .. new_err) end
        return nil
    end
    return go and safe(go.add_ref, go)
end
-- a mesh's file is loaded: a fresh, undrawn object given it has joints
local function mesh_loaded(path, folder)
    local go = new_object("coop8_friend_lookprobe", folder)
    if not go then return false end
    local n = 0
    pcall(function()
        go:call("set_DrawSelf", false)
        local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        m:call("setMesh", sdk.create_resource("via.render.MeshResource", path .. ".mesh"):create_holder("via.render.MeshResourceHolder"))
        local js = go:call("get_Transform"):call("get_Joints")
        n = js and #coop8_elements(js) or 0
    end)
    pcall(go.call, go, "destroy", go)
    return n > 0
end

local CHANGE6 = nil              -- TreeLayer.changeMotion(bank, id, frame, blend frames, mode, ?)
local function change6()
    if not CHANGE6 then
        for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
            if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then CHANGE6 = m end
        end
    end
    return CHANGE6
end
-- a character's face part playing its own facial bank (start_face_of starts the idle clip once the bank is in)
local function add_face(go, bank_path)
    local fb = go and file_holder("via.motion.MotionBankResource", "via.motion.MotionBankResourceHolder", bank_path)
    local fmo = fb and add(go, "via.motion.Motion")
    if not fmo then return nil end
    local ftl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(ftl.call, ftl, ".ctor")
    safe(fmo.call, fmo, "setLayerCount", 1); safe(fmo.call, fmo, "setLayer", 0, ftl)
    local fdb = sdk.create_instance("via.motion.DynamicMotionBank")
    if fdb then fdb = fdb:add_ref(); safe(fdb.call, fdb, ".ctor"); safe(fmo.call, fmo, "setDynamicMotionBankCount", 1); safe(fmo.call, fmo, "setDynamicMotionBank", 0, fdb) end
    safe(fmo.call, fmo, "set_MotionBankAsset", fb)
    safe(fmo.call, fmo, "setupMotionBank")
    return { layer = ftl }
end
-- A character's hair colour and values (COOP8_LOOKS hair): its hair part's "...Hair..." materials (not Rose's cap) get
-- them once the part's material has loaded (tint_hair, looked at twice a second, 10 s at most).
local function hair_of(objs, c)
    local go = c and c.hair and objs[c.hair[1]]
    return go and { go = go, rgb = c.hair[2], vars = c.hair[3] } or nil
end
local function tint_hair(h, now)
    if not h or h.done or now < (h.next_t or 0) then return end
    h.next_t, h.tries = now + 0.5, (h.tries or 0) + 1
    local m = safe(h.go.call, h.go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local n = 0
    if m and safe(m.call, m, "get_MaterialReady") == true then
        local col = Vector4f.new(h.rgb[1], h.rgb[2], h.rgb[3], 1.0)
        for i = 0, (safe(m.call, m, "get_MaterialNum") or 0) - 1 do
            if (safe(m.call, m, "getMaterialName", i) or ""):find("Hair") then
                for k = 0, (safe(m.call, m, "getMaterialVariableNum", i) or 0) - 1 do
                    local vn = safe(m.call, m, "getMaterialVariableName", i, k)
                    if vn == "BaseColor" and pcall(m.call, m, "setMaterialFloat4", i, k, col) then
                        n = n + 1
                    elseif vn and h.vars and h.vars[vn] then
                        pcall(m.call, m, "setMaterialFloat", i, k, h.vars[vn] + 0.0)   -- a float: an integer arrives as garbage
                    end
                end
            end
        end
    end
    if n > 0 then h.done = true
    elseif h.tries > 20 then h.done = true log("hair: the character's hair material never loaded: it keeps its own colour") end
end

-- The friend's body: Ethan's third-person meshes, or the friend's character's (its first mesh the animated root).
local function build_ghost(player)
    -- What a build that stopped halfway made (an error after its first object) goes before this one. Kept, every try
    -- added its objects to the scene, and the next body built took them all on as its own (bot A 2026-12-05: a build
    -- error 24 times a second, 2436 parts, and the game crashed a moment later; t_ghost_half_build). Said once a second.
    if #G.objs > 0 then
        local t = math.floor(os.clock())
        if G.half_t ~= t then G.half_t = t log("build: the last build stopped halfway; its " .. #G.objs .. " objects removed") end
        destroy_ghost()
    end
    local folder = player:call("get_Folder")
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local c = LOOK.ready and LOOK.ready == LOOK.key and coop8_look_by_key(LOOK.ready) or nil
    if c and not c.parts then c = nil end
    if c and not mesh_loaded(c.dir .. c.parts[1], folder) then
        log("build: " .. c.name .. "'s files aren't loaded now: the friend's body is Ethan until they are")
        LOOK.ready, c = nil, nil
    end
    local parts = {}
    if c then
        for i, p in ipairs(c.parts) do parts[i] = { i == 1 and "coop8_friend" or ("coop8_friend_" .. p:match("[^/]+$")), c.dir .. p } end
    else
        for i, p in ipairs(PARTS) do parts[i] = { p[1], TPS .. p[2] } end
    end
    for i, p in ipairs(parts) do
        local go = create:call(nil, p[1], folder)
        if not go then log("build: create failed for " .. p[1]) destroy_ghost() return false end
        go = go:add_ref(); safe(go.call, go, ".ctor")
        safe(go.call, go, "set_DrawSelf", false)
        local m = add(go, "via.render.Mesh")
        local h, mh = holders(p[2])
        m:call("setMesh", h); m:call("set_Material", mh)
        safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
        add(go, "via.render.ComputeSkinning")
        safe(go.call, go, "set_UpdateSelf", true)
        G.objs[#G.objs + 1] = go
        if i == 1 then
            G.root, G.rtr = go, go:call("get_Transform")
            local sc = coop8_look_size(c, coop8_mercs_stage ~= nil and coop8_mercs_stage() == true)     -- (COOP8_LOOKS)
            if sc ~= 1.0 then safe(G.rtr.call, G.rtr, "set_LocalScale", Vector3f.new(sc, sc, sc)) end
        else
            local tr = go:call("get_Transform")
            safe(tr.call, tr, "set_Parent", G.rtr)
            safe(tr.call, tr, "set_SameJointsConstraint", true)
        end
    end
    G.shown = false
    -- Animation (Molded Together recipe): constructed TreeLayer, DynamicMotionBank, player's bank + joint map. A
    -- character plays Ethan's clips on its own skeleton (the joints it shares with him by name).
    local pm = player:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local mo = add(G.root, "via.motion.Motion")
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
    mo:call("setLayerCount", 2); mo:call("setLayer", 0, tl)
    -- Layer 1 = upper body, as on the player (TreeLayer JointMaskID 50, BaseLayerNo 0, 2026-11-27): the friend's arms
    -- (gun held 2153, aiming 2101, aiming on the move 2130...) from coop8_weapons.lua's "wpose"; off (blend 0) by default.
    local tl2 = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl2.call, tl2, ".ctor")
    mo:call("setLayer", 1, tl2)
    safe(tl2.call, tl2, "set_JointMaskID", 50); safe(tl2.call, tl2, "set_BaseLayerNo", 0); safe(tl2.call, tl2, "set_BlendRate", 0.0)
    G.upper_clip, G.upper_w, G.upper_want, G.upper_rebank, G.upper_req, G.upper_off_clip = nil, 0.0, nil, nil, nil, nil
    G.upper_bank, G.hold_wait = nil, nil
    -- slot 0: an event's or an object's list (put_list); slot 1: the character's plain weapon poses (hold_bank)
    local db = sdk.create_instance("via.motion.DynamicMotionBank")
    -- (a hold that can't be set up only means the character's own clips: it must not stop the build halfway)
    local hok, hdb = true, nil
    if db and c and c.hold then hok, hdb = pcall(hold_bank, c.hold.list) end
    if not hok then log("build: " .. tostring(c.name) .. "'s held-weapon clips couldn't be set up: " .. tostring(hdb)) hdb = nil end
    if db then db = db:add_ref(); safe(db.call, db, ".ctor"); safe(mo.call, mo, "setDynamicMotionBankCount", hdb and 2 or 1); safe(mo.call, mo, "setDynamicMotionBank", 0, db) end
    if hdb then safe(mo.call, mo, "setDynamicMotionBank", 1, hdb) end
    G.hold = hdb and { type = c.hold.type, db = hdb } or nil
    -- An empty DynamicMotionBank: the list the old body had in its own is gone with it (an action in progress comes
    -- back with the friend's next change or re-sync).
    G.slot0, G.ext, G.ext_playing = nil, nil, nil
    -- third person: the player's own assets (the same files); first person: loaded by path
    local own = player_is_tps(player)
    local bank = own and pm and safe(pm.call, pm, "get_MotionBankAsset") or tps_asset("bank")
    local cbank = c and c.bank and file_holder("via.motion.MotionBankResource", "via.motion.MotionBankResourceHolder", c.bank)
    G.banks, G.bank_types, G.bank_kind = cbank and { own = cbank, ethan = bank } or nil, c and c.bank_types or nil, cbank and "own" or "ethan"
    -- Ethan's, kept for the weapon types the character has no clips for, is held too: the holder the player's Motion
    -- hands out was gone a moment later, and the body switched to it had no bank at all - Rose with the knife in hand
    -- never got ready and was built again every 20 s, unseen (t_look_knife, 2026-12-02; v0.5.6 too)
    if cbank and bank then safe(bank.add_ref, bank) end
    if cbank then bank = cbank end
    if bank then safe(bank.add_ref, bank); mo:call("set_MotionBankAsset", bank) end
    local jm = own and pm and safe(pm.call, pm, "get_JointMap") or tps_asset("jmap")
    if jm then safe(jm.add_ref, jm); safe(mo.call, mo, "set_JointMap", jm) end
    safe(mo.call, mo, "setupMotionBank")
    G.motion = mo
    -- Secondary bones. Ethan: his jacket and hood (without them the hoodie pokes through the jacket at the waist), the
    -- player's own chain in third person, loaded by path in first. A character: its own chain on the root, and a part's
    -- own (the coats; a Motion beside it, as the chain ran on bot B).
    if c then
        if c.chain then add_chain(G.root, file_holder("via.motion.ChainResource", "via.motion.ChainResourceHolder", c.chain)) end
        for i, path in pairs(c.part_chain or {}) do
            local go = G.objs[i]
            if go then
                add(go, "via.motion.Motion")
                add_chain(go, file_holder("via.motion.ChainResource", "via.motion.ChainResourceHolder", path))
            end
        end
    else
        local pc = player:call("getComponent(System.Type)", sdk.typeof("via.motion.Chain"))
        add_chain(G.root, own and pc and safe(pc.call, pc, "get_ChainAsset") or tps_asset("chain"))
    end
    local files = { JC_TWIST }
    if not c then files[#files + 1] = JC_ETHAN end
    for _, p in ipairs(c and c.jcns or {}) do files[#files + 1] = p end
    files[#files + 1] = JC_MUSCLE
    add_constraints(G.root, files)
    -- A character's face plays its own facial idle clip (start_face, once its bank is in): blinks and small moves.
    -- (Ethan's face keeps the drawn blink, apply_blink.)
    if c and c.facial then G.face = add_face(G.objs[c.facial[1]], c.facial[2]) end
    G.hair = hair_of(G.objs, c)
    G.look_key, G.flare = c and c.key or "ethan", c and c.flare or nil
    G.lift = select(2, coop8_look_size(c, coop8_mercs_stage ~= nil and coop8_mercs_stage() == true))
    if not c then sync_parts(player) end
    for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
        if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then G.change = m end
    end
    G.state, G.t_build = "waiting_clip", os.clock()
    log("build: ghost built hidden (" .. #G.objs .. " parts, " .. (c and c.name or "Ethan") .. ")")
    return true
end
-- a character's facial idle clip (bank 0, clip 0), asked for until it binds (twice a second, 10 s at most)
local function start_face_of(f, now)
    if not f or f.done or not change6() or now < (f.next_t or 0) then return end
    f.next_t, f.tries = now + 0.5, (f.tries or 0) + 1
    local endf = tonumber(safe(f.layer.call, f.layer, "get_EndFrame") or 0) or 0
    if endf > 0 then f.done, f.ok = true, true return end
    if f.tries > 20 then f.done = true log("face: the character's facial clip never bound") return end
    pcall(CHANGE6.call, CHANGE6, f.layer, 0, 0, 0.0, 0.0, 2, 0)
    safe(f.layer.call, f.layer, "set_Speed", 1.0)
end
local function start_face(now) start_face_of(G.face, now) end

-- The friend's pick: their character's files are asked for, and once loaded the body is built again as them (it is
-- Ethan, or the character before, until then; a pick whose files never load leaves it as it is).
-- (2026-12-22) "ethan" is the story's own player: in Shadows of Rose that is Rose (LOOK.pick = what the friend picked,
-- LOOK.key = who that is in the story we are in; the game's player there is pl3000).
function coop8_ghost_look_for(pick, rose) return rose and pick == "ethan" and "rose" or pick end
do
local rose_pl = { addr = nil, v = false }
function coop8_ghost_rose_player(go)
    local a = go and safe(go.get_address, go)
    if a and a ~= rose_pl.addr then
        local n = safe(go.call, go, "get_Name")
        if n then rose_pl.addr, rose_pl.v = a, tostring(n):find("^pl3000") ~= nil end
    end
    return a ~= nil and rose_pl.v
end
end
local function settle_look(player)
    local key = coop8_ghost_look_for(LOOK.pick or "ethan", coop8_ghost_rose_player(player))
    if key ~= LOOK.key then LOOK.key, LOOK.failed = key, nil end
end
local function update_look(now, player)
    settle_look(player)
    local c = coop8_look_by_key(LOOK.key)
    local want = c.parts and c.key or nil          -- nil: Ethan, his own meshes
    if not want then
        LOOK.ready = nil
        if LOOK.res_key then release_look_files() end
        if G.look_key ~= "ethan" then
            log("look: the friend's body is Ethan again")
            destroy_ghost()                        -- built again next frame
        end
        return
    end
    if G.look_key == want or LOOK.failed == want then return end
    if LOOK.res_key ~= want then
        ask_look_files(c)
        LOOK.wait_t0, LOOK.probe_t = now, 0
    end
    -- each body gets its own LOOK_WAIT s (review 2026-11-30: a body built again after a load kept the first wait's
    -- start, so one probe that missed made the friend Ethan for the rest of the session)
    if LOOK.probe_root ~= G.root then LOOK.probe_root, LOOK.wait_t0 = G.root, now end
    if now < (LOOK.probe_t or 0) then return end
    LOOK.probe_t = now + 0.25
    local folder = safe(G.root.call, G.root, "get_Folder")
    if not folder then return end
    for _, p in ipairs(c.parts) do
        if not mesh_loaded(c.dir .. p, folder) then
            if now - LOOK.wait_t0 > LOOK_WAIT then
                LOOK.failed = want
                log("look: " .. c.name .. "'s files didn't load in " .. LOOK_WAIT .. " s (" .. p .. "): the body stays as it is")
            end
            return
        end
    end
    if LOOK.loaded_key ~= want then      -- (said once per pick)
        LOOK.loaded_key = want
        log(string.format("look: %s's files loaded in %.1f s", c.name, now - LOOK.wait_t0))
    end
    LOOK.ready = want
    log("look: the friend's body is built again as " .. c.name)
    destroy_ghost()                                -- built again next frame, as the character
end
-- for the bot tests: the friend's pick here, what their body is built as, and its parts when that is the pick
function coop8_ghost_look_state()
    local dressed = G.look_key ~= nil and G.look_key ~= "ethan" and G.look_key == LOOK.key
    return { key = LOOK.key, dressed = dressed, built_as = G.look_key, objs = dressed and G.objs or {}, failed = LOOK.failed,
        lift = G.lift or 0, face = G.face ~= nil and G.face.ok == true,
        waiting = LOOK.key ~= "ethan" and G.look_key ~= LOOK.key and LOOK.failed ~= LOOK.key }
end
-- for the bot tests: the body's state, the legs' clip memory and when it was last placed (the frame clock's reading;
-- t_ghost_rebuild_stance, t_ghost_load_place)
function coop8_ghost_body_state()
    return { state = G.state, stance = G.stance, walk_t = G.walk_t, placed_t = G.smooth and G.smooth.t, objs = #G.objs,
        held = G.fmove ~= nil and G.fmove.on == true }      -- (held: an event or a grab has their body; coop8_press.lua)
end

-- Our own character in third person (2026-11-30, owner: "even though he showed up for the bot the friend bot the
-- actual third person player still saw himself as ethan"). With a character picked (coop8_my_look) and our player in
-- third person, our player is drawn as them: the character's first mesh follows our player's own joints
-- (SameJointsConstraint, as v0.4.4 dressed the friend's body), so the game's own animation, foot and hand IK and the
-- gun in our hand fit it exactly (our player's blend trees can't be replayed clip by clip on another skeleton); its
-- other meshes follow it, and its own chains, coat flare and face are as on the friend's body. Our player's own
-- third-person Ethan meshes are switched off while it shows, and on again when the pick is Ethan, in first person,
-- during a cutscene (the game shows its own Ethan in them) and when this script goes.
local SELF = { key = nil, objs = {}, res = {}, player = nil, off = {}, wait_t0 = 0, probe_t = 0 }
local function self_show_ethan()
    SELF.hiding = false
    for _, m in ipairs(SELF.off) do if coop8_alive(m) then pcall(m.call, m, "set_Enabled", true) end end
    SELF.off = {}
end
local function self_off()
    for _, go in ipairs(SELF.objs) do if coop8_alive(go) then pcall(go.call, go, "destroy", go) end end
    SELF.objs, SELF.key, SELF.player, SELF.face, SELF.rtr, SELF.show_t, SELF.in_scene, SELF.hair = {}, nil, nil, nil, nil, nil, nil, nil
    SELF.head, SELF.head_hidden = {}, false
    self_show_ethan()
end
coop8_ghost_self_off = self_off
pcall(re.on_script_reset, function()
    if coop8_ghost_gen ~= GEN then return end
    pcall(self_off)
    pcall(destroy_ghost)          -- ("Reset scripts" left the old body standing beside the new one, review 2026-12-21)
end)
-- our player's third-person Ethan meshes off (kept, to be switched on again); again each frame if the game drew them
-- (playtest 2026-12-19, "after most cutscenes ethan model would show back up and overlap") Taken only once, as a scene
-- ended, a mesh the game still had off then and switched on a moment later was never taken: Ethan stood in our
-- character. Now our player's meshes are looked at again twice a second, and a third-person one that is on is taken too.
local function self_hide_ethan(player)
    local now = os.clock()
    if #SELF.off == 0 or not SELF.off_t or now - SELF.off_t > 0.5 or now < SELF.off_t then
        SELF.off_t = now
        local have = {}
        for _, m in ipairs(SELF.off) do have[m] = true end
        for path, m in pairs(meshes_of(player)) do      -- (only those the game has on: the ones it has off stay off when
            if not have[m] and path:find(TPS, 1, true) and safe(m.call, m, "get_Enabled") ~= false then  -- we switch ours on)
                SELF.off[#SELF.off + 1] = m
            end
        end
    end
    for _, m in ipairs(SELF.off) do if safe(m.call, m, "get_Enabled") ~= false then pcall(m.call, m, "set_Enabled", false) end end
    SELF.hiding = true
end
-- (bot A 2026-12-19) The game can switch Ethan's hair and face on in every frame, before drawing it (seen after a
-- cutscene, and after a third-person load: at PrepareRendering on in 120 of 120 frames) - switched off only in
-- on_frame, after the frame was drawn, his head showed in our character's. So they are switched off again just before
-- the frame is drawn too, while our character shows (SELF.hiding: set by update_self in play only; a load's new
-- player clears it).
pcall(re.on_pre_application_entry, "PrepareRendering", function()
    if coop8_ghost_gen ~= GEN or not SELF.hiding then return end
    for _, m in ipairs(SELF.off) do
        if coop8_alive(m) and safe(m.call, m, "get_Enabled") == true then pcall(m.call, m, "set_Enabled", false) end
    end
end)
local function self_ask_files(c, now)
    for _, r in ipairs(SELF.res) do pcall(r.release, r) end
    SELF.res, SELF.res_key, SELF.wait_t0, SELF.failed = {}, c.key, now, nil
    local function ask(rtype, path)
        local r = safe(sdk.create_resource, rtype, path)
        if r then pcall(r.add_ref, r) SELF.res[#SELF.res + 1] = r end
    end
    for _, p in ipairs(c.parts) do
        ask("via.render.MeshResource", c.dir .. p .. ".mesh")
        ask("via.render.MeshMaterialResource", c.dir .. p .. ".mdf2")
    end
    if c.chain then ask("via.motion.ChainResource", c.chain) end
    for _, p in pairs(c.part_chain or {}) do ask("via.motion.ChainResource", p) end
    if c.facial then ask("via.motion.MotionBankResource", c.facial[2]) end
end
-- A first-person moment in a third-person game (an event the game shows from Ethan's eyes: putting Rose in her crib,
-- scripted events): our character's head parts are hidden while the camera is at the head, as the game keeps Ethan's
-- own head out of its view (owner 2026-11-30: "when we go to a scripted event I can see heisenbergs face in first
-- person"). Only the head: the arms stay, so the event's hands are our character's. Cutscenes that can be skipped
-- still hide the whole character and show the game's own Ethan (below).
local HEAD_PARTS = { "face", "eyes", "hair", "head", "glasses", "nightvision" }
local function is_head_part(path)
    local p = path:lower()
    for _, k in ipairs(HEAD_PARTS) do if p:find(k, 1, true) then return true end end
    return false
end
local HEAD_NEAR, HEAD_FAR = 0.45, 0.55   -- m from the head joint: at the head under NEAR, away again over FAR (third person
                                         -- stands 1 m+ off; review 2026-11-30: one line flickered the head at 0.45 m)
local function camera_at_head(player, hidden)
    local near = coop8_test_head_near or (hidden and HEAD_FAR or HEAD_NEAR)        -- (coop8_test_head_near: bot tests)
    local cam = sdk.get_primary_camera()
    local cp = cam and safe(function() return cam:call("get_GameObject"):call("get_Transform"):call("get_Position") end)
    local tr = safe(player.call, player, "get_Transform")
    local h = tr and safe(tr.call, tr, "getJointByName", "Head")
    local hp = h and safe(h.call, h, "get_Position")
    if not (cp and hp) then return false end
    return (cp.x - hp.x) ^ 2 + (cp.y - hp.y) ^ 2 + (cp.z - hp.z) ^ 2 < near * near
end
coop8_ghost_is_head_part = is_head_part
-- The friend's body too close to see (owner 2026-12-05: crawling under the cabinet together, the two characters
-- overlapped): hidden within CLOSE_NEAR m of our body (across, on the same floor: CLOSE_FLOOR) or of our camera (to
-- the body's height, BODY_TOP), and drawn again a step away, past CLOSE_FAR. Its held and back items follow it (drawn
-- with coop8_ghost_body()'s shown flag), and it is still placed and animated meanwhile.
-- C: the rule's record (C.hidden); me, cam: {x, y, z} (our player's feet, our camera) or nil; fx, fy, fz: the friend's
-- feet. Returns whether the body is too close to see.
local CLOSE_NEAR, CLOSE_FAR, CLOSE_FLOOR, BODY_TOP = 0.5, 0.8, 1.2, 1.7
function coop8_ghost_too_close(C, me, cam, fx, fy, fz)
    local lim = coop8_test_close_near or (C.hidden and CLOSE_FAR or CLOSE_NEAR)     -- (coop8_test_close_near: bot tests)
    local close = false
    if me then
        local dx, dz = fx - me.x, fz - me.z
        close = dx * dx + dz * dz < lim * lim and math.abs(fy - me.y) < CLOSE_FLOOR
    end
    if not close and cam then
        local hy = math.max(fy, math.min(fy + BODY_TOP, cam.y))        -- the body's height nearest the camera
        local dx, dy, dz = fx - cam.x, hy - cam.y, fz - cam.z
        close = dx * dx + dy * dy + dz * dz < lim * lim
    end
    C.hidden = close
    return close
end
local CLOSE = {}
local function xyz(v) return v and { x = v.x, y = v.y, z = v.z } or nil end
local function too_close_now(player, fx, fy, fz)
    -- (v0.6.4: with player collision on, coop8_press.lua keeps us apart, and only a body at our camera is hidden)
    local tr = not (coop8_press_holds and coop8_press_holds()) and safe(player.call, player, "get_Transform") or nil
    local me = tr and xyz(safe(tr.call, tr, "get_Position"))
    local cam = sdk.get_primary_camera()
    local cp = cam and safe(function() return cam:call("get_GameObject"):call("get_Transform"):call("get_Position") end)
    return coop8_ghost_too_close(CLOSE, me, xyz(cp), fx, fy, fz)
end
local function self_build(c, player, folder)
    local ptr = player:call("get_Transform")
    SELF.head, SELF.head_hidden = {}, false
    for i, p in ipairs(c.parts) do
        local go = new_object("coop8_self_" .. p:match("[^/]+$"), folder)
        if go then
            safe(go.call, go, "set_DrawSelf", false)
            local m = add(go, "via.render.Mesh")
            local h, mh = holders(c.dir .. p)
            m:call("setMesh", h); m:call("set_Material", mh)
            safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
            add(go, "via.render.ComputeSkinning")
            safe(go.call, go, "set_UpdateSelf", true)
            local tr = go:call("get_Transform")
            tr:call("set_Parent", i == 1 and ptr or SELF.rtr)
            safe(tr.call, tr, "set_LocalPosition", Vector3f.new(0, 0, 0))
            safe(tr.call, tr, "set_LocalRotation", Quaternion.new(1, 0, 0, 0))
            tr:call("set_SameJointsConstraint", true)
            SELF.objs[#SELF.objs + 1] = go
            if is_head_part(p) then SELF.head[go] = true end
            if i == 1 then SELF.rtr = tr end
        else
            -- any part the engine refused: the whole build fails (the parts are found by their place in the list: the
            -- face, the hair colour and the chains would land on the wrong meshes; review 2026-11-30)
            return false
        end
    end
    local root = SELF.objs[1]
    if c.chain then
        add(root, "via.motion.Motion")
        add_chain(root, file_holder("via.motion.ChainResource", "via.motion.ChainResourceHolder", c.chain))
    end
    for i, path in pairs(c.part_chain or {}) do
        local go = SELF.objs[i]
        if go then
            add(go, "via.motion.Motion")
            add_chain(go, file_holder("via.motion.ChainResource", "via.motion.ChainResourceHolder", path))
        end
    end
    SELF.face = c.facial and add_face(SELF.objs[c.facial[1]], c.facial[2]) or nil
    SELF.hair = hair_of(SELF.objs, c)
    return true
end
local function update_self(player, now)
    -- not while a load or scene change runs (the parts and our player's meshes go with it: calls on them throw)
    if coop8_in_play and not coop8_in_play() then SELF.hiding = false return end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then SELF.hiding = false return end
    local addr = safe(player.get_address, player)
    if SELF.player and SELF.player ~= addr then
        -- a new player object (a load): our parts went with the old one, and so did the meshes we had switched off;
        -- forgotten without calling them (each call on a gone object is an engine exception line, t_load_quiet.py)
        SELF.objs, SELF.off, SELF.key, SELF.player, SELF.face, SELF.rtr, SELF.show_t, SELF.in_scene, SELF.hair = {}, {}, nil, nil, nil, nil, nil, nil, nil
        SELF.head, SELF.head_hidden, SELF.hiding = {}, false, false
        SELF.wait_t0, SELF.failed = now, nil          -- (its own wait, as the friend's body gets: review 2026-11-30)
    end
    local c = coop8_my_look and not (coop8_mercs_stage and coop8_mercs_stage()) and coop8_look_by_key(coop8_my_look) or nil
    if c and not c.parts then c = nil end
    if not c or not player_is_tps(player) then
        if SELF.key or #SELF.off > 0 or #SELF.objs > 0 then self_off() end
        if SELF.res_key then for _, r in ipairs(SELF.res) do pcall(r.release, r) end SELF.res, SELF.res_key = {}, nil end
        return
    end
    if SELF.key == c.key and SELF.player == addr then
        if coop8_cutscene_running and coop8_cutscene_running(now) then
            if not SELF.in_scene then
                SELF.in_scene = true
                for _, go in ipairs(SELF.objs) do pcall(go.call, go, "set_DrawSelf", false) end
                self_show_ethan()
            end
            return
        end
        if SELF.in_scene or (SELF.show_t and now >= SELF.show_t) then
            SELF.in_scene, SELF.show_t = nil, nil
            for _, go in ipairs(SELF.objs) do pcall(go.call, go, "set_DrawSelf", true) end
            SELF.head_hidden = false
        end
        if not SELF.show_t then
            self_hide_ethan(player)
            local at_head = camera_at_head(player, SELF.head_hidden == true)
            if at_head ~= (SELF.head_hidden == true) then
                SELF.head_hidden = at_head
                for go in pairs(SELF.head or {}) do pcall(go.call, go, "set_DrawSelf", not at_head) end
            end
        end
        start_face_of(SELF.face, now)
        tint_hair(SELF.hair, now)
        return
    end
    if SELF.key or #SELF.objs > 0 then self_off() end     -- another pick, or a new player object (a load)
    if SELF.res_key ~= c.key then self_ask_files(c, now) end
    if SELF.failed == c.key or now < SELF.probe_t then return end
    SELF.probe_t = now + 0.25
    local folder = safe(player.call, player, "get_Folder")
    if not folder then return end
    for _, p in ipairs(c.parts) do
        if not mesh_loaded(c.dir .. p, folder) then
            if now - SELF.wait_t0 > LOOK_WAIT then
                SELF.failed = c.key
                log("our character: " .. c.name .. "'s files didn't load in " .. LOOK_WAIT .. " s: we stay Ethan in third person")
            end
            return
        end
    end
    SELF.player = addr
    if not self_build(c, player, folder) then self_off() return end
    SELF.key, SELF.player, SELF.show_t = c.key, addr, now + 0.1   -- shown a moment later (posed by then), Ethan off then
    log("our character in third person: " .. c.name .. " (" .. #SELF.objs .. " parts)")
end
function coop8_ghost_self_state()
    local heads = 0
    for _ in pairs(SELF.head or {}) do heads = heads + 1 end
    return { key = SELF.key, objs = #SELF.objs, ethan_off = #SELF.off, face = SELF.face ~= nil and SELF.face.ok == true,
        head_parts = heads, head_hidden = SELF.head_hidden == true,
        failed = SELF.failed, shown = SELF.key ~= nil and not SELF.in_scene and not SELF.show_t }
end

-- The character's own bank for a weapon type it has, Ethan's for one it hasn't (COOP8_LOOKS bank / bank_types); the
-- clips are asked for again with the new bank (as on a weapon type change)
local function use_bank_for(bt)
    if not (G.banks and bt and G.motion) then return end
    local want = (G.bank_types and G.bank_types[bt]) and "own" or "ethan"
    if want == G.bank_kind or not G.banks[want] then return end
    G.bank_kind = want
    safe(G.motion.call, G.motion, "set_MotionBankAsset", G.banks[want])
    safe(G.motion.call, G.motion, "set_TargetBankType", bt)
    safe(G.motion.call, G.motion, "setupMotionBank")
    G.upper_clip, G.cur_clip, G.upper_rebank = nil, nil, true
end
-- curve: via.motion.InterpolationCurve (0 linear - ours - 1 smooth, the game's own for the player's actions); mode:
-- via.motion.InterpolationMode (2 CrossFade - ours: the old clip plays on under the new - 1 FrontFade: held still)
local function play(id, blend, curve, mode)
    if G.cur_clip == id or not G.change then return end
    local layer = safe(G.motion.call, G.motion, "getLayer", 0)
    if not layer then return end
    if G.cur_clip == nil then safe(layer.call, layer, "set_Resource", nil) end
    local ok = pcall(G.change.call, G.change, layer, 0, id, 0.0, G.cur_clip and (blend or BLEND_DIR) + 0.0 or 0.0,
        mode or 2, curve or 0)
    safe(layer.call, layer, "set_Speed", 1.0)
    if ok then G.cur_clip, G.layer, G.clip_t = id, layer, os.clock() end
end

-- The friend's upper body (coop8_weapons.lua): play their layer-1 clip on our layer 1, or switch it off (nil).
-- bank_type: the friend's Motion.TargetBankType (which weapon's clips: 100 handgun, 115 shotgun...); weapon clips
-- don't load without it (2170 had EndFrame 0 on type 0, 141 on type 100, 2026-11-27).
-- The layer comes in and goes out over UPPER_FADE s (fade_upper, every frame), not at once (2026-12-01; owner: "only
-- certain animations were choppy or jittery like when he goes under the barbwire and when he opens the closet doors"):
-- switched in one frame, the arms jumped 75-88 degrees as an interaction started (the knife pose going off a moment
-- before the drawn body got there) and as it ended (bots, t_jack_smooth.py). G.upper_w = the layer's weight now,
-- G.upper_want = where it is going. In over UPPER_FADE_IN s (review 2026-12-01: over 0.3 s a quick action - a hit, a
-- block, a shot - showed muted), out over UPPER_FADE s. G.upper_req = the clip asked for last (set up again after the
-- clips are), G.upper_off_clip = the one going out after "wpose -" (the aim bend follows it out, apply_bend).
local UPPER_FADE = 0.3
local UPPER_FADE_IN = 0.15
-- Which bank the arms' clip plays from: a plain pose (2000-2036) of the weapon type the character holds as Ethan does
-- (COOP8_LOOKS hold), while the body is on the character's own bank, from Ethan's list (HOLD_BANK) once it's in;
-- anything else from the body's bank (0). Also returns whether it waits for the list (the character's own clip until
-- then; asked again, hold_retry).
local function arms_bank(clip, bank_type)
    local h = G.hold
    if not (h and G.bank_kind == "own" and clip and clip >= 2000 and clip <= 2036) then return 0, false end
    if (bank_type or safe(G.motion.call, G.motion, "get_TargetBankType")) ~= h.type then return 0, false end
    if safe(h.db.call, h.db, "hasDynamicMotion", HOLD_BANK, clip, 0) == true then return HOLD_BANK, false end
    return 0, true
end
-- (playtest 2026-12-19: the karambit's and the rocket pistol's moves didn't show) Chris's bonus weapons' own weapon
-- types aren't in the bank of a game that doesn't own them (bots, every character: type 300 - the Gyrojet - has no
-- fire clip 2150/2153, 310 - the karambit - no swing 2150; 320 and 330, the USM-AI's and the Dragoon's, play): the
-- friend's poses of those types play Ethan's handgun's and knife's.
coop8_ghost_TYPE_ALIAS = { [300] = 100, [310] = 30 }
function coop8_ghost_bank_alias(bt) return bt and coop8_ghost_TYPE_ALIAS[bt] or bt end
function coop8_ghost_upper(clip, bank_type)
    if coop8_ghost_gen ~= GEN or not coop8_ghost_there() or not G.motion or not G.change then return false end
    bank_type = coop8_ghost_bank_alias(bank_type)
    local layer = safe(G.motion.call, G.motion, "getLayer", 1)
    if not layer then return false end
    use_bank_for(bank_type)
    if bank_type and safe(G.motion.call, G.motion, "get_TargetBankType") ~= bank_type then
        safe(G.motion.call, G.motion, "set_TargetBankType", bank_type)
        safe(G.motion.call, G.motion, "setupMotionBank")
        G.upper_clip = nil          -- play it again with the new clips
        G.cur_clip = nil            -- and the legs' clip too
        G.upper_rebank = true
    end
    -- during a gesture (hand on a door), plain idle / walking arm poses only update what comes back after it
    if G.gesture_until and os.clock() < G.gesture_until and (clip == nil or (clip >= 2000 and clip <= 2036)) then
        G.gesture_prev = clip
        return true
    end
    G.upper_req = clip
    if clip == nil then
        G.upper_fade = UPPER_FADE
        G.upper_want, G.upper_off_clip, G.upper_clip = 0.0, G.upper_clip or G.upper_off_clip, nil
        return true
    end
    G.upper_fade, G.upper_off_clip = UPPER_FADE_IN, nil
    local bank, wait = arms_bank(clip, bank_type)
    G.hold_wait = wait and (G.hold_wait or os.clock()) or nil
    if G.upper_clip ~= clip or G.upper_bank ~= bank then
        -- blended from the clip on the layer while the layer shows; at once while it doesn't, or when the clips were
        -- just set up again (nothing to blend from)
        local blend = ((G.upper_w or 0) > 0.01 and not G.upper_rebank) and 8.0 or 0.0
        local ok = pcall(G.change.call, G.change, layer, bank, clip, 0.0, blend, 2, 0)
        if not ok then return false end
        safe(layer.call, layer, "set_Speed", 1.0)
        safe(layer.call, layer, "set_BlendRate", (G.upper_w or 0) + 0.0)
        G.upper_clip, G.upper_bank, G.upper_rebank = clip, bank, nil
    end
    -- Some ids don't play here (2000-2036 under some weapon types: MotionID stayed 4294967295, 2026-11-27; 2001 with
    -- the knife's type 30 does, 2026-12-01). Anything that didn't take: the layer goes off at once (nothing on it to
    -- fade), the arms follow the legs.
    local now_id = safe(layer.call, layer, "get_MotionID")
    if now_id == nil or now_id >= 4294967295 then
        safe(layer.call, layer, "set_BlendRate", 0.0)
        G.upper_w, G.upper_want = 0.0, 0.0
        return false
    end
    G.upper_want = 1.0
    return true
end
-- the layer's weight one frame on toward where it is going (G.upper_fade s for the whole way)
local function fade_upper(now)
    local dt = math.max(0, math.min(0.1, now - (G.upper_ft or now)))
    G.upper_ft = now
    local want, cur = G.upper_want, G.upper_w or 0
    if want == nil or want == cur or not G.motion or G.state ~= "ready" then return end
    if coop8_in_play and not coop8_in_play() then return end
    -- not drawn (a body just built, or hidden): nothing seen to fade - it shows with its arms already there (review
    -- 2026-12-01: the friend appeared after every load with the gun hanging, and lifted it over 0.3 s)
    if not G.shown then cur = want
    else
        local step = dt / (G.upper_fade or UPPER_FADE)
        cur = want > cur and math.min(want, cur + step) or math.max(want, cur - step)
    end
    local layer = safe(G.motion.call, G.motion, "getLayer", 1)
    if not layer then return end
    safe(layer.call, layer, "set_BlendRate", cur + 0.0)
    G.upper_w = cur
end
-- (by the draw clock, v0.5.8: by os.clock() here - re.on_frame's moment wanders 5-22 ms into the frame, in 1 ms steps -
-- the weight stepped 0.71-1.48 of the frame's time; by the frame clock it went on by a stall in one frame, then at half
-- the world's speed: t_upper_fade_even)
-- The arms' plain pose asked for again while Ethan's list for it isn't in yet (arms_bank; the friend's game sends a pose
-- only when it changes): every 0.5 s, for 10 s at most
local function hold_retry(now)
    if not (G.hold_wait and G.upper_req) or now - (G.hold_ask or 0) < 0.5 then return end
    G.hold_ask = now
    if now - G.hold_wait > 10 then G.hold_wait = nil return end
    coop8_ghost_upper(G.upper_req)
end
re.on_frame(function()
    if coop8_ghost_gen ~= GEN then return end
    coop8_each_friend(function()
        if not coop8_ghost_there() then return end
        local ok, err = pcall(fade_upper, coop8_draw_clock())
        if not ok and not G.fade_err then G.fade_err = true log("arm fade error: " .. tostring(err)) end
        ok, err = pcall(hold_retry, os.clock())
        if not ok and not G.hold_err then G.hold_err = true log("arm pose retry error: " .. tostring(err)) end
    end)
end)

-- A short gesture on the friend's upper body when their own game sent no arm pose for it: the hand on a door they
-- open (General_613_TouchDoor_Start 3160, 40 frames, from the animation catalogue). In third person the game puts
-- the hand on the door with IK, which isn't shared, so this stands in for it. Only when layer 1 is free.
-- The arms' plain idle / walking poses (2000-2036) give way to it; a real action (aiming, attacking) doesn't. The
-- pose underneath comes back when the gesture is over.
local function plain_pose(c) return c == nil or (c >= 2000 and c <= 2036) end
function coop8_ghost_gesture(clip, seconds)
    if coop8_ghost_gen ~= GEN or not coop8_ghost_there() or not G.motion or not G.change or not plain_pose(G.upper_clip) then return false end
    local layer = safe(G.motion.call, G.motion, "getLayer", 1)
    if not layer then return false end
    if not pcall(G.change.call, G.change, layer, 0, clip, 0.0, 6.0, 2, 0) then return false end
    safe(layer.call, layer, "set_Speed", 1.0)
    -- a clip on the layer now: the next one blends from it (review 2026-12-01: a bank type change while the arms were
    -- off left the flag set through the gesture, and the arms popped as a door reach ended)
    G.upper_rebank, G.upper_off_clip = nil, nil
    G.upper_want, G.upper_fade = 1.0, 0.15      -- in quickly when the layer was off: the gesture is short
    G.gesture_prev, G.upper_clip, G.upper_bank = G.upper_clip, clip, 0
    G.gesture_until = os.clock() + (seconds or 1.2)
    return true
end
function coop8_ghost_gesture_active() return G.gesture_until ~= nil and os.clock() < G.gesture_until end
re.on_frame(function()
    if coop8_ghost_gen ~= GEN then return end
    coop8_each_friend(function()
        if not G.gesture_until or os.clock() < G.gesture_until then return end
        G.gesture_until = nil
        if not coop8_ghost_there() then G.gesture_prev = nil return end
        local prev = G.gesture_prev
        G.gesture_prev, G.upper_clip = nil, nil
        if prev then coop8_ghost_upper(prev)
        else G.upper_want, G.upper_fade = 0.0, UPPER_FADE end
    end)
end)

local JACK_BANK = 902          -- the bank id an event's list plays under (coop8_ghost_jack)
-- The friend's clips from outside our bank (an event's, an object's): their list, by the path their game has it
-- loaded from, goes into our body's DynamicMotionBank (slot 0, made at build) under bank_id, and the clip plays on
-- layer 0 from there once it's in (the decision below). Until 2026-12-01 none of these ever played, from v0.2 on: the
-- bank id needs OverwriteBankID (without it the list kept its own id and (bank_id, clip) was found nowhere), and an
-- event's list went in as a via.motion.MotionBank object where a resource holder belongs (set_MotionBank). The body
-- held no pose under the friend's streamed one (EndFrame 0), and the hips jumped up to 2 m as the stream let go of it
-- (bots, t_jack_smooth.py). Loaded by path, a list is in after a moment (the first ask finds nothing, as the stand
-- clip at build) - but only from the path the game resolves it to ("_GE/Environment/..."): the scene's own spelling
-- ("Environment/...", on an event this game hasn't used since its load) never loads. Lists are kept once asked for.
local LISTS = {}
local function put_list(path, bank_id)
    if G.slot0 and G.slot0.path == path and G.slot0.bank == bank_id then return true end
    local db = safe(G.motion.call, G.motion, "getDynamicMotionBank", 0)
    local h = LISTS[path]
    if not h then
        local r = safe(sdk.create_resource, "via.motion.MotionListResource", path)
        if r then r:add_ref() h = safe(r.create_holder, r, "via.motion.MotionListResourceHolder") end
        if h then h:add_ref_permanent() LISTS[path] = h end      -- (kept: add_ref alone let a kept holder go, 2026-12-15)
    end
    if not (db and h) then log("the friend's clip list isn't here: " .. tostring(path)) return false end
    safe(db.call, db, "set_MotionList", h)
    safe(db.call, db, "set_OverwriteBankID", true)
    safe(db.call, db, "set_BankID", bank_id)
    -- type 0: the clips play under any weapon's type, and the check below asks for type 0
    safe(db.call, db, "set_OverwriteBankType", true)
    safe(db.call, db, "set_BankType", 0)
    safe(G.motion.call, G.motion, "setDynamicMotionBank", 0, db)
    safe(G.motion.call, G.motion, "setupMotionBank")
    G.slot0 = { path = path, bank = bank_id }
    log("the friend's clip list: " .. path .. " as bank " .. bank_id)
    return true
end
-- An outside clip (an object-driven action: a layer-0 clip of the friend's from a bank of theirs other than 0, 1, 100)
function coop8_ghost_ext(path, bank_id, clip)
    if coop8_ghost_gen ~= GEN or not coop8_ghost_there() or not G.motion then return false end
    -- An event's clip (coop8_ghost_jack) keeps the body until "wjack -": the friend's game sends "wjack" before "wext"
    -- in a frame, so an outside clip ending as an event starts ("wext -") cleared the event's clip just set, and the
    -- event's own clip seen as an outside one (a jack bank with an id of its own) would have replaced it with a list
    -- that isn't read (review 2026-12-01).
    local jack_on = G.ext ~= nil and G.ext.bank == JACK_BANK
    -- over: the walking clips come back blended from the outside clip (G.cur_clip stays -1, "something else on the
    -- layer"); reset to nil they started at once, legs jumping up to 32 degrees (bots 2026-12-01)
    if path == nil then
        if not jack_on then G.ext, G.ext_playing = nil, nil end
        return true
    end
    if jack_on then return true end
    if not put_list(path, bank_id) then return false end
    G.ext, G.ext_t = { bank = bank_id, clip = clip }, os.clock()
    return true
end

-- An event's motion jack on the friend's body (crawls, closets, shelves, ladders, grabs): the event's list, by the path
-- the friend's game sends, under bank id 902 (the event's own bank id is 0, which is our main bank's). key: which
-- event, for the body's clip ("name#bank": a grab's controller moves with its enemy); nil ("wjack -"): the event is over
-- (only an event's clip ends here; an outside clip ends with "wext -"). move: its controller where it stands
-- ("name@x,y,z", as jack_key_for gives our own), for same_move below; recorded even when the list can't be had.
function coop8_ghost_jack(key, path, clip, move)
    if coop8_ghost_gen ~= GEN then return false end
    -- the friend's move, for same_move (below): which controller, and whether the friend is in it or when they left it
    if key ~= nil then G.fmove = { key = move or key, on = true, t = os.clock() }
    elseif G.fmove and G.fmove.on then G.fmove.on, G.fmove.t = false, os.clock() end
    if not coop8_ghost_there() or not G.motion then return false end
    if key == nil then
        if G.ext and G.ext.bank == JACK_BANK then G.ext, G.ext_playing = nil, nil end
        return true
    end
    if type(path) ~= "string" or not put_list(path, JACK_BANK) then return false end
    G.ext, G.ext_t = { bank = JACK_BANK, clip = clip, key = key }, os.clock()
    return true
end

-- Two players in one scripted move. A passage is made for one: the friend, in first person, crawled through the
-- cellar's closet passage (sm80_397_Closet_00_GoThrough) 4.4 s behind the owner and saw him crouched in the air above
-- him - ahead in the same crawl, then crouched at its way out - and crawling under the cabinet together the owner saw
-- the two bodies overlap (playtest 2026-12-05; the friend's crawl was his own press: a prop's state sent from the
-- other game takes no player, bot B on the elevator lever). Our player's body and the friend's are drawn where they
-- are (t_jack_smooth: the drawn hip within 0.00-0.05 m in an event). So while our player's move runs, the friend's
-- body is hidden if the friend has been in that same move (the same controller, "name@x,y,z" as "wjack" sends it)
-- within same_move.FOR s: ahead of us in it, or just out of it.
--   coop8_ghost_same_move(ours, theirs, theirs_t, now)   ours: our move's controller (nil: none); theirs, theirs_t:
--       the friend's last move's controller and when the friend was last seen in it (nil: never)
local same_move = { FOR = 60, was = false }
function coop8_ghost_same_move(ours, theirs, theirs_t, now)
    return ours ~= nil and ours == theirs and theirs_t ~= nil and now - theirs_t <= same_move.FOR
end
-- whether the friend's body is hidden for it now (our move: coop8_weapons' jack_key_for, looked at only while our
-- layer 0 is jacked; os.clock, as coop8_ghost_jack's times)
function same_move.now(player)
    local f = G.fmove
    local hide = false
    if f then
        local mo = safe(player.call, player, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l0 = mo and safe(mo.call, mo, "getLayer", 0)
        if l0 and safe(l0.call, l0, "get_Jacked") == true and jack_key_for then
            local now = os.clock()
            hide = coop8_ghost_same_move(safe(jack_key_for, player), f.key, f.on and now or f.t, now)
        end
    end
    if hide ~= same_move.was then
        same_move.was = hide
        log(hide and ("the friend's body hidden: both in " .. tostring(f and f.key)) or "the friend's body shown again (out of the move)")
    end
    return hide
end

-- Weaponless (type 0) ids that some weapons' lists have clips of their own under (animation catalogue,
-- player_animation_banks.txt): kept under the weapon's type, the body played that one - 6000 Handgun_110_Punch is the
-- weapon's _300_Idle_Start under 101, 116 and 120; 5100 Other_101_Drop_v1 is ReadyToAim; 2300-2303 the guard's loops
-- are the grenade launcher's idle under 300; 2306, 3000, 3001, 3010, 9010 likewise (review 2026-12-01). These switch
-- to type 0. (757-759, 1757, 2757 are the guard's hits there too: the same move, gun in hand.)
local LEGS_TYPE0_ONLY = { [2300] = true, [2301] = true, [2302] = true, [2303] = true, [2306] = true, [3000] = true,
    [3001] = true, [3010] = true, [5100] = true, [6000] = true, [9010] = true }
-- The friend's full-body action (legs too): clip with their bank type, or nil when it's over.
-- hold_frame (optional): the clip is held still on that frame (a pose, e.g. sitting while down) instead of playing
-- blend, curve, mode (optional, "wlegs"): the frames, InterpolationCurve and InterpolationMode the friend's game blended
-- into the clip with; the body comes into it the same way (2026-12-01: 4 frames, linear, crossfading, for every action -
-- the legs flicked into a drop the game eases into over 20 frames, smooth: R_Shin 13 degrees a frame, the friend's own
-- under 4; crossfading, the drop's 40-frame loop wrapped under the landing: 12 in a frame). Without: 4, linear, cross.
function coop8_ghost_legs(clip, bank_type, hold_frame, blend, curve, mode)
    bank_type = coop8_ghost_bank_alias(bank_type)
    if coop8_ghost_gen ~= GEN or not G.motion then return false end
    if clip == nil then
        G.legs_action, G.legs_hold, G.legs_blend, G.legs_curve, G.legs_mode = nil, nil, nil, nil, nil
        return true
    end
    G.legs_hold = hold_frame
    G.legs_blend = (type(blend) == "number" and blend >= 0 and blend <= 120) and blend + 0.0 or nil
    G.legs_curve = (curve == 1 or curve == 2 or curve == 3) and math.floor(curve) or nil
    G.legs_mode = (type(mode) == "number" and mode >= 0 and mode <= 7) and math.floor(mode) or nil
    -- A first-person friend's body actions (dropping down, landing...) come with type 0, the weaponless lists, while
    -- their arms come with the weapon's. Our one TargetBankType can't be both: switched to 0 for the legs, the arms'
    -- clip was set up again with nothing to blend from and jumped 83 degrees (bots 2026-12-01). The weaponless clips
    -- play under a weapon's type as well (406 / 408 / 414 / 2790: the same EndFrame under 30 as under 0, frames
    -- moving), so type 0 doesn't replace a weapon's; a clip that doesn't play under it switches then (G.legs_bt0).
    local cur = safe(G.motion.call, G.motion, "get_TargetBankType")
    G.legs_bt0 = bank_type == 0 and cur ~= nil and cur ~= 0 and not LEGS_TYPE0_ONLY[clip]
    if G.legs_bt0 then bank_type = nil end
    use_bank_for(bank_type)
    if bank_type and cur ~= bank_type then
        safe(G.motion.call, G.motion, "set_TargetBankType", bank_type)
        safe(G.motion.call, G.motion, "setupMotionBank")
        G.upper_clip, G.cur_clip, G.upper_rebank = nil, nil, true
    end
    G.legs_action, G.legs_t = clip, os.clock()
    return true
end

-- Events (Molded Together's reliable channel): coopnet_ev_out.txt holds "<id>\t<text>" lines with ids always
-- growing; CoopNet.cs sends each once, reliably. Other scripts call coop8_send_event(text) and add a function to
-- coop8_event_handlers to receive the friend's.
coop8_event_handlers = coop8_event_handlers or {}
-- The first id of a run: the clock's seconds x 1000, so a later run of the game always starts above an earlier one's
-- (audit 2026-12-18: it was (os.time() % 1000000) * 1000, which starts again from 0 every 11.57 days - and CoopNet took
-- the highest id in the file the last run left as sent: in the first run after such a moment nothing this game sent as
-- an event went out, all run long. CoopNet now also drops an earlier run's file at its start.)
function coop8_ev_first_seq(t) return math.tointeger(t) * 1000 end
coop8_ev_out = coop8_ev_out or { seq = coop8_ev_first_seq(os.time()), lines = {} }
-- Several events at once: one write of the file and one log line (why: what they are; nil logs nothing). The re-sync
-- (~180 lines) went out one by one, each rewriting the file and logging, about 5 ms a line: the game stood still for a
-- second whenever a friend joined or came back (2026-12-02). The file keeps the newest 200 lines, and every line from
-- the last 2 s: CoopNet looks ~500 times a second and sends each new id once, so a line pushed out before it looked (a
-- burst of over 200) was never sent. Returns how many went out.
-- (2026-12-23) That write cost 5 ms of a frame, each time: the lines go in place into a kept-open file (coopnet_ev_out.dat, as the
-- link's below) once our CoopNet says it reads it: "@O 1" in the head of what it writes for us. An older one doesn't: the .txt.
function coop8_ev_told(text) return text ~= nil and ("\n" .. text:sub(1, 600)):find("\n@O 1\n", 1, true) ~= nil end
function coop8_ev_write(text)
    local K = coop8_link
    local f = K.ev_says and coop8_link_handle("e")
    if f then
        K.en = (K.en or os.time()) + 1                       -- (not from 1: scripts started again would repeat a number)
        if pcall(function()
            assert(f:seek("set", 0))
            assert(f:write(string.format("L %d %d\n", K.en, #text) .. text .. "\nE " .. K.en .. "\n"))
        end) then return end
        pcall(f.close, f) K.e = nil
    end
    fs.write(K.names.ev_old or "coopnet_ev_out.txt", text)
end
function coop8_send_events(texts, why)
    local E, now, n = coop8_ev_out, os.clock(), 0
    E.at = E.at or {}                                   -- when each line was queued (os.clock)
    for _, text in ipairs(texts) do
        -- drop-in (coop8_join.lua): while this game is joining a friend, only the join talk goes out, so nothing from
        -- the joiner's own save (its story, chapter, doors...) can move the friend's game
        if not coop8_join_allows or coop8_join_allows(text:match("^@>%d (.*)$") or text) then
            E.seq = E.seq + 1
            E.lines[#E.lines + 1] = E.seq .. "\t" .. text
            E.at[#E.lines] = now
            n = n + 1
        end
    end
    if n == 0 then return 0 end
    local drop = 0
    while #E.lines - drop > 200 and (E.at[drop + 1] or 0) < now - 2 do drop = drop + 1 end
    if drop > 0 then
        local lines, at = {}, {}
        for i = drop + 1, #E.lines do lines[#lines + 1], at[#lines + 1] = E.lines[i], E.at[i] end
        E.lines, E.at = lines, at
    end
    coop8_ev_write(table.concat(E.lines, "\n") .. "\n")
    if why then log("sent " .. n .. " lines: " .. why) end
    return n
end
function coop8_send_event(text, quiet)
    -- (quiet: frequent lines such as the health share)
    if coop8_send_events({ text }) == 1 and not quiet then log("sent: " .. text) end
end

-- Network files ---------------------------------------------------------------------------------------------
local seq = 0
local last_send = 0
local send_prev, send_speed = nil, 0
-- Crouching, from the clip our body plays. Weaponless: the crouch clips above. With a weapon out (bank type not 0)
-- the clips come from that weapon's list, where every 4000-4999 clip is a crouch one (third-person catalogue: 415
-- of 416 in 22 weapon lists); playtest 2026-11-29: both players crouched in the cellar with handguns out and each
-- saw the other standing. (First person has no crouch clips in its weapon lists: it needs the game's own flag.)
function coop8_ghost_is_crouch(mid, bt)
    if CROUCH_IDS[mid] then return true end
    return bt ~= 0 and mid >= 4000 and mid < 5000
end
-- Hide the friend's body for a cutscene: one runs here, or the friend's sample says one runs in their game. Pure.
function coop8_ghost_hide_for_scene(flags, scene_here)
    if scene_here then return true end
    return flags ~= nil and (flags & F_SCENE) ~= 0
end
-- The game's own crouch state (2026-11-29): app.PlayerHandTouch.isPlayerCrouch(), on the player in both modes. In
-- first person crouching with a weapon changes no clip at all (bot B: L0 = 0, L1 = 2420 standing and crouched), so
-- the clips can't tell; this flag can. The component is looked up again when the player object changes.
local crouch_c = { addr = nil, ht = nil }
function coop8_ghost_crouching(player)
    -- only in play: while a save loads the component isn't ready and asking threw a NullReferenceException 30 times
    -- a second into the log (bot A, 2026-11-29)
    if coop8_in_play and not coop8_in_play() then return false end
    local a = player and safe(player.get_address, player)
    if not a then return false end
    if crouch_c.addr ~= a then
        crouch_c.addr = a
        crouch_c.ht = safe(player.call, player, "getComponent(System.Type)", sdk.typeof("app.PlayerHandTouch"))
    end
    return crouch_c.ht ~= nil and safe(crouch_c.ht.call, crouch_c.ht, "isPlayerCrouch") == true
end
-- Our own place and facing for the friend, read before the frame is drawn (2026-12-28, bots in the lift to House Beneviento): in re.on_frame,
-- after the drawing, a player who stood still in a moving car was read where they had been before they stepped in, for as long as they stood:
-- the friend saw them at the bottom of the shaft. The frame's own update has them right. Pure: the kept place, if it's this player's and new.
coop8_ghost_own = {}
function coop8_ghost_own_place(o, addr, now)
    if not addr or o.addr ~= addr or not o.at or now < o.at or now - o.at > 0.1 then return nil end
    return o.p, o.q
end
re.on_pre_application_entry("PrepareRendering", coop8_guard("own place", function()
    if coop8_ghost_gen ~= GEN then return end
    local o = coop8_ghost_own
    o.at = nil
    if coop8_in_play and not coop8_in_play() then return end
    local props = sdk.get_managed_singleton("app.PropsManager")
    local go = props and props:get_field("<Player>k__BackingField")
    local tr = go and go:call("get_Transform")
    if tr then o.p, o.q, o.addr, o.at = tr:call("get_Position"), tr:call("get_Rotation"), go:get_address(), os.clock() end
end))
local function send_state(player, now)
    if now - last_send < 1.0 / SEND_HZ then return end
    last_send = now
    local tr = player:call("get_Transform")
    local p, q = coop8_ghost_own_place(coop8_ghost_own, safe(player.get_address, player), os.clock())
    if not p then p, q = tr:call("get_Position"), tr:call("get_Rotation") end
    if send_prev and now > send_prev.t then
        local v = math.sqrt((p.x - send_prev.x) ^ 2 + (p.z - send_prev.z) ^ 2) / (now - send_prev.t)
        send_speed = send_speed * 0.6 + v * 0.4
    end
    send_prev = { x = p.x, z = p.z, t = now }
    -- Stance: crouch from the clip our body plays (crouch clips are separate ids); walk vs jog from our speed.
    local flags = F_VALID
    if coop8_cutscene_running and coop8_cutscene_running(now) then flags = flags | F_SCENE end
    local pm = safe(player.call, player, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l0 = pm and safe(pm.call, pm, "getLayer", 0)
    local mid = l0 and safe(l0.call, l0, "get_MotionID")
    local bt = pm and safe(pm.call, pm, "get_TargetBankType") or 0
    if coop8_ghost_crouching(player) or (mid and coop8_ghost_is_crouch(mid, bt)) then flags = flags | F_CROUCH
    elseif (mid and WALK_IDS[mid]) or send_speed < SEND_WALK_BELOW then flags = flags | F_WALK end
    seq = seq + 1
    -- "A <n>": the newest received event we've handled (CoopNet drops acknowledged events from coopnet_rx.txt)
    -- Snapshot (CoopNet sends it unreliably, newest wins; the friend gets it under "@E1"): lines from the other
    -- scripts' coop8_snapshot_providers (enemy positions...), as "seq <n>" ... "end". Molded Together's format.
    if coop8_snapshot_providers and now - (coop8_snap_t or 0) >= 1 / 15 then
        local lines = {}
        for _, f in ipairs(coop8_snapshot_providers) do
            local ok, l = pcall(f, now)
            if ok and l then for _, x in ipairs(l) do lines[#lines + 1] = x end end
        end
        if #lines > 0 or coop8_snap_had then
            coop8_snap_t = now
            coop8_snap_seq = (coop8_snap_seq or 0) + 1
            coop8_snap_had = #lines > 0          -- one empty snapshot after the last line, then nothing new
            coop8_snap_text = string.format("seq %d\nt %.3f\n", coop8_snap_seq, now) .. table.concat(lines, "\n") .. (#lines > 0 and "\n" or "") .. "end\n"
        end
    end
    -- Where we look, from the camera we see through (first or third person; its -Z is where it looks): pitch
    -- (radians, up positive) and yaw from our body's facing (radians, from its +Z toward its +X; CoopNet's "camera
    -- relative to body"). Sent in the sample's lookYaw / lookPitch slots (lookYaw was always 0 before 2026-11-29);
    -- the friend's body turns its head by them, or bends its spine while we aim (apply_look).
    local pitch, yaw = 0, 0
    pcall(function()
        local c = sdk.get_primary_camera()
        local fwd = c:call("get_GameObject"):call("get_Transform"):call("get_Rotation") * Vector3f.new(0, 0, -1)
        pitch = math.asin(math.max(-1, math.min(1, fwd.y)))
        local v = Quaternion.new(q.w, -q.x, -q.y, -q.z) * fwd
        if math.abs(v.x) + math.abs(v.z) > 1e-4 then yaw = math.atan(v.x, v.z) end
    end)
    if coop8_test_pitch then pitch = coop8_test_pitch end     -- bot tests only (a bot's camera won't tilt when set)
    if coop8_test_yaw then yaw = coop8_test_yaw end
    coop8_link_write(string.format("S %d %.4f %.4f %.4f %.4f %.5f %.5f %.5f %.5f %d %d %.3f %.4f %.4f\nA %d\n",
        seq, now, p.x, p.y, p.z, q.x, q.y, q.z, q.w, flags, 1, now % 1000, yaw, pitch, coop8_ev_ack or 0) .. (coop8_snap_text or ""))
    return true
end

-- The link's two files (2026-12-22). fs.read / fs.write open a file each time, about 0.6 ms here, and this did both 30 times a
-- second: the dearest thing the mod did. coopnet_tx.dat (ours) and coopnet_rx.dat (CoopNet's) hold the same texts, are kept
-- open by both and written in place, for next to nothing: "L <n> <bytes>", the text, "E <n>" (CoopNet.cs, LinkFile). Without
-- them (an older CoopNet, a file that won't open) the older coopnet_tx.txt / coopnet_rx.txt are used; coop8_link_files = true
-- asks for those (tests).
coop8_link = coop8_link or {}
coop8_link.names = coop8_link.names or { r = "coopnet_rx.dat", w = "coopnet_tx.dat" }
coop8_link.names.e = coop8_link.names.e or "coopnet_ev_out.dat"
-- what the file holds -> n, text; nil: not one whole text (yet). Second value then: how many bytes it needs. Pure.
function coop8_link_unpack(all)
    local n, len, from = all:match("^L (%d+) (%d+)\n()")
    if not n or #len > 7 then return nil end
    local tail = "\nE " .. n .. "\n"
    local to = from + tonumber(len) - 1
    if #all < to + #tail then return nil, to + #tail end
    if all:sub(to + 1, to + #tail) ~= tail then return nil end
    return tonumber(n), all:sub(from, to)
end
function coop8_link_handle(which)
    local K = coop8_link
    if coop8_link_files then return nil end
    if K[which] then return K[which] end
    local now = os.clock()
    if K[which .. "t"] and now - K[which .. "t"] < 2 and now >= K[which .. "t"] then return nil end        -- (tried just now)
    K[which .. "t"] = now
    local ok, f = pcall(io.open, K.names[which], "r+b")                       -- (never made here: CoopNet makes them)
    if not ok or not f or not pcall(f.setvbuf, f, "no") then return nil end   -- (unbuffered: a buffer would give old text again)
    K[which] = f
    return f
end
-- what CoopNet has for us, the same text again while nothing is new
function coop8_link_read()
    local K, f = coop8_link, coop8_link_handle("r")
    if f then
        local ok, n, text = pcall(function()
            -- (review and race test 2026-12-22) Whole only in this order: the head, the end mark (there = that write is done), the
            -- text, and the head once more (the same = no newer write has begun). Any other order let two texts through as one.
            for _ = 1, 3 do                                                   -- (caught halfway through a write: once more)
                f:seek("set", 0)
                local first = f:read(48) or ""
                if first == "" then return nil end
                local head = first:match("^L %d+ %d+\n")
                local k, len = first:match("^L (%d+) (%d+)\n")
                if k and k == K.seen then return K.seen, K.text end
                len = tonumber(len)
                if head and len <= 4194304 then
                    local fin = "\nE " .. k .. "\n"
                    f:seek("set", #head + len)
                    if f:read(#fin) == fin then
                        f:seek("set", 0)
                        local whole, got = coop8_link_unpack(f:read(#head + len + #fin) or "")
                        f:seek("set", 0)
                        if whole and f:read(#head) == head then return k, got end
                    end
                end
            end
        end)
        local now = os.clock()
        if ok and n and (n ~= K.seen or not K.new_t) then
            K.seen, K.text, K.new_t, K.old, K.ev_says = n, text, now, nil, coop8_ev_told(text)
        elseif ok and K.text and now - K.new_t > 3 and now - (K.old_t or -100) > 3 then
            -- (review 2026-12-22) nothing new for a while: what if the running CoopNet doesn't use this file (it couldn't open it, or
            -- an older one was put back)? Then it writes the .txt, which one that does deletes: that is read till this one moves.
            K.old_t = now
            local t = fs.read(K.names.old or "coopnet_rx.txt")
            if t and K.old and t ~= K.old then
                K.text, K.ev_says = nil, false
                log("the link's kept-open file isn't used by this CoopNet: the older files")
            end
            K.old = t
        end
        if ok and K.text then return K.text end
        if not ok then pcall(f.close, f) K.r = nil end
    end
    return fs.read(K.names.old or "coopnet_rx.txt")
end
function coop8_link_write(text)
    local K = coop8_link
    -- (only to a CoopNet that has written its own, as it does when it starts: an older one doesn't read ours)
    if not K.text and not coop8_link_files then coop8_link_read() end
    local f = K.text and coop8_link_handle("w")
    if f then
        K.n = (K.n or 0) + 1
        if pcall(function()
            assert(f:seek("set", 0))
            assert(f:write(string.format("L %d %d\n", K.n, #text) .. text .. "\nE " .. K.n .. "\n"))
        end) then return end
        pcall(f.close, f) K.w = nil
    end
    fs.write("coopnet_tx.txt", text)
end

local buf = {}          -- friend samples, oldest first: {seq, t, px..qw, flags, recv}
local rx_st = { seq = -1, t = -1e9 }     -- the friend's last sample taken (coop8_ghost_s1_take)
local offset = nil      -- local clock minus friend clock (smallest seen = least delayed; coop8_ghost_offset_step)
local last_rx_text = nil
local last_arrival = -1e9
-- Whether to apply the friend's snapshot ("seq <seq>", "t <their clock>"): not the one applied last, nor an older one
-- (review 2026-12-02: when the friend's game starts sending us parts, a whole snapshot it sent just before can land
-- after newer ones; applied, the enemies and a held pose stepped back, and a second or more back their buffers started
-- over). A clock over 5 s behind is the friend's game started again (their scripts reloaded keep the clock).
function coop8_snap_take(st, seq, t)
    if not seq or seq == st.seq then return false end
    if t and st.t and t < st.t and t > st.t - 5 then return false end
    st.seq, st.t = seq, t
    return true
end
local snap_taken = {}
-- The friend's samples from one read of coopnet_rx.txt ("@S1": CoopNet keeps their last 32, in the order they came;
-- rows: each one's numbers, oldest first). st = { seq, t }: the last one taken (seq -1: none yet). take(f) for each
-- sample newer than the last one taken, in order; restart() first when the friend's game or scripts started again -
-- their counter starts from 0 again (2026-11-27: after a script reload every sample was dropped as "old" and the body
-- froze, hidden): a big step back in the counter, or in their clock. Only the rows after the last one taken are looked
-- at: the rest were, in an earlier read. (Playtest 2026-12-05: 26 restarts in one second after the friend loaded a save,
-- in your log; bots: their game sends nothing for ~4 s while it loads, and the samples from before it, still among
-- the 32 for another second and over 5 s older than the newest, were taken for a restart on every read - the friend's
-- whole sample history thrown away each time. t_rx_gap.)
function coop8_ghost_s1_take(st, rows, restart, take)
    local first = 1
    if st.seq >= 0 then
        for i = #rows, 1, -1 do
            if rows[i][1] == st.seq and rows[i][2] == st.t then first = i + 1 break end
        end
    end
    for i = first, #rows do
        local f = rows[i]
        if #f >= 14 then
            if st.seq >= 0 and (f[1] < st.seq - 300 or f[2] < st.t - 5) then
                st.seq, st.t = -1, -1e9
                restart()
            end
            if f[1] > st.seq then
                st.seq, st.t = f[1], f[2]
                take(f)
            end
        end
    end
end
coop8_snapshot_providers = coop8_snapshot_providers or {}
coop8_snapshot_handlers = coop8_snapshot_handlers or {}
-- The friend's newest sample (for the other scripts: who is nearer to an enemy...), or nil when the link is quiet: the
-- current friend's (coop8_use), or friend k's.
function coop8_friend_pos(now, k)
    local s = coop8_friend_last
    if k and k ~= coop8_slot then s = coop8_slots_on[k] and coop8_slot_data.ghost[k] and coop8_slot_data.ghost[k].last end
    if not s or (now or os.clock()) - s.recv > 3 then return nil end
    return s
end
-- The friend nearest to x, y, z of those heard from: their slot and sample (what we drop is for one of them alone).
function coop8_nearest_friend(now, x, y, z)
    local k, best, at = nil, nil, nil
    for _, f in ipairs(coop8_friends_here(now)) do
        local d = x and (f.s.px - x) ^ 2 + (f.s.py - y) ^ 2 + (f.s.pz - z) ^ 2 or 0
        if not best or d < best then k, best, at = f.k, d, f.s end
    end
    return k, at
end
-- Every friend heard from now: { { k = slot, s = sample } }
function coop8_friends_here(now)
    local out = {}
    for k = 1, 3 do local s = coop8_friend_pos(now, k) if s then out[#out + 1] = { k = k, s = s } end end
    return out
end
-- How fast the friend is going down (2026-12-15: nobody is put at a friend who is falling - in another co-op mod the
-- host fell out of the world after one). Over the last FALL_SPAN s of their samples, in m/s; 0 with too few. Pure.
local FALL_SPAN = 0.25
function coop8_ghost_fall_speed(b)
    local n = b[#b]
    if not n then return 0 end
    for i = #b - 1, 1, -1 do
        local dt = n.t - b[i].t
        if dt >= FALL_SPAN then return (b[i].py - n.py) / dt end
    end
    return 0
end
function coop8_friend_fall_speed(now)
    if not coop8_friend_pos(now) then return 0 end
    return coop8_ghost_fall_speed(buf)
end
-- Re-sync (2026-11-27). Events sent while a game's CoopNet was restarting were lost for good: the plugin restarts its
-- event count at 1 while our "A <n>" still said 50, so it threw every new event away as handled (the bot's story
-- stopped at c02_1_Main 300 while the owner went on to 700, and doors / animals stayed behind). So:
--   * a new stamp on coopnet_rx.txt ("@R <run>", one per start of our CoopNet) = it restarted: the ack starts again
--     from 0 (coop8_ev_restarted; until 2026-12-05 coopnet_status.txt's evRecv lower than our ack was taken for one:
--     written once a second, it lagged a burst of events, and every event still in coopnet_rx.txt was handled again);
--   * after that, and whenever the friend's samples start arriving again after a quiet spell, we send "hello";
--   * a "hello" from the friend is answered with our whole shared state, through every script's
--     coop8_resync_providers (each returns event lines in its usual format; their handlers only move forward).
-- With more than one friend (2026-12-22): everybody answers a hello with what is their own (coop8_resync_personal: the
-- scripts' providers for our look, gun, pose, health...), the world only the host and to the host, to that friend alone ("@>k").
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_personal = coop8_resync_personal or {}
coop8_slot_hello = coop8_slot_hello or {}          -- friends 2 and 3: { was = said hello to, t = answered at }
function coop8_send_resync_to(k, why)
    local st, now = coop8_slot_hello[k] or {}, os.clock()
    coop8_slot_hello[k] = st
    if st.t and now - st.t < 10 and now >= st.t or not coop8_send_events then return end
    st.t = now
    local whole = k == 1 or coop8_is_host_now()        -- (a guest's friend 1 is the host: it hears what we have)
    local all = {}
    for _, f in ipairs(coop8_resync_providers) do
        if whole or coop8_resync_personal[f] then
            local ok, lines = pcall(f)
            if ok and lines then for _, l in ipairs(lines) do all[#all + 1] = "@>" .. k .. " " .. l end end
        end
    end
    coop8_send_events(all, (whole and "the re-sync" or "what is ours") .. " to friend " .. k .. " (" .. tostring(why) .. ")")
end
local resync_t, hello_t, status_t2, friend_was_here = -100, -100, 0, false
function coop8_send_resync(why)
    local now = os.clock()
    if now - resync_t < 10 or not coop8_send_events then return end
    resync_t = now
    local all = {}
    for _, f in ipairs(coop8_resync_providers) do
        local ok, lines = pcall(f)
        if ok and lines then for _, l in ipairs(lines) do all[#all + 1] = l end end
    end
    -- in one go (2026-12-02: line by line, the game stood still for a second)
    coop8_send_events(all, "the re-sync (" .. tostring(why) .. ")")
end
-- the hello after our link restarted is owed until a hello goes out: one sent less than 10 s before (a load's) held
-- it back, and it was never sent again (review M11, 2026-11-29), though the friend's answer to that earlier one may
-- have been lost in the restart
local hello_due = nil
local function say_hello(why)
    local now = os.clock()
    if now - hello_t < 10 or not coop8_send_event then return false end
    hello_t, hello_due = now, nil
    -- "hello <s>": s = seconds this game has been playing without the friend (coop8_join.lua picks host / joiner)
    local alone = coop8_join_alone and coop8_join_alone()
    -- our mod version first: the friend's game compares the two at the hello (coop8_join.lua, audit 2026-12-18)
    if coop8_version then coop8_send_event("modver " .. coop8_version, true) end
    coop8_send_event(alone and string.format("hello %.0f", alone) or "hello")
    log("hello sent (" .. why .. ")")
    return true
end
-- Our own game loading counts as the friend coming back (2026-11-29, bots): it has no player for a moment (the frame
-- loop below), and once it is settled again it says hello, so the friend answers with its whole state. Before, a
-- game that loaded an older save stayed on it: the host reloaded and the crest gate the friend had opened was shut
-- again, without the crests, for good (the friend's game had never left, so nobody said hello).
local our_load = false
local function watch_link(now)
    if now - status_t2 < 2 then return end
    status_t2 = now
    -- (a restart of our CoopNet is seen in read_rx: coop8_ev_restarted)
    if hello_due then say_hello(hello_due) end
    for k = 2, 3 do                              -- another friend who is here: a hello to them alone
        local st = coop8_slot_hello[k] or {}
        coop8_slot_hello[k] = st
        if not coop8_friend_pos(now, k) then st.was = nil
        elseif not st.was and (coop8_settled == nil or coop8_settled(now)) and coop8_send_event then
            st.was = true
            if coop8_version then coop8_send_event("@>" .. k .. " modver " .. coop8_version, true) end
            coop8_send_event("@>" .. k .. " hello")
        end
    end
    local here = coop8_friend_pos and coop8_friend_pos(now) ~= nil
    if here and not friend_was_here then
        -- the answer changes this game's world: only once it is settled (loaded and steady); and again at the next
        -- look if a hello went out less than 10 s ago (it wasn't sent)
        if coop8_settled and not coop8_settled(now) then return end
        if not say_hello(our_load and "our game loaded" or "the friend is back") then return end
        our_load = false
    end
    friend_was_here = here
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_ghost_gen ~= GEN then return end
    local h = text:match("^hello ?(%S*)$")
    local many = coop8_many_friends()
    if h and from and from > 1 then
        -- (a session's host is the host for whoever comes, friend 1 or not)
        if coop8_join_forced and coop8_join_forced() == "host" and coop8_join_on_hello then pcall(coop8_join_on_hello, tonumber(h)) end
        coop8_send_resync_to(from, "they said hello")
        return
    end
    if h and many then
        if coop8_join_on_hello then pcall(coop8_join_on_hello, tonumber(h)) end
        coop8_send_resync_to(1, "they said hello")
        return
    end
    if h then
        if coop8_join_on_hello then pcall(coop8_join_on_hello, tonumber(h)) end
        -- a game that is joining sends none of its own state: it takes the friend's
        if not (coop8_join_role and coop8_join_role() == "joiner") then coop8_send_resync("the friend said hello") end
        return
    end
    if text == "joinsync" and many then
        coop8_slot_hello[from or 1] = coop8_slot_hello[from or 1] or {}
        coop8_slot_hello[from or 1].t = nil
        coop8_send_resync_to(from or 1, "they reached our chapter")
        return
    end
    if text == "joinsync" then
        resync_t = -100                     -- the joiner reached our chapter: everything again, now
        coop8_send_resync("the friend reached our chapter")
    end
end
-- Our body's mesh parts for the friend (see sync_parts): sent by a third-person game when they change (looked at
-- every 2 s), and in the re-sync; the friend's are put on their body here.
local parts_t, parts_sent = -100, nil
local function send_parts(player, now)
    if now - parts_t < 2 or not coop8_send_event then return end
    parts_t = now
    local t = own_parts(player)
    if not t or next(t) == nil then return end
    local s = coop8_ghost_parts_format(t)
    if s == parts_sent then return end
    if coop8_join_allows and not coop8_join_allows("gparts " .. s) then return end     -- held back now: next look
    parts_sent = s
    coop8_send_event("gparts " .. s)
    log("our body's parts sent: " .. s)
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_ghost_gen ~= GEN or not parts_sent then return nil end
    return { "gparts " .. parts_sent }
end
coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_ghost_gen ~= GEN then return end
    local s = text:match("^gparts ?(.*)$")
    if not s then return end
    G.friend_parts = coop8_ghost_parts_parse(s)
    local player = get_player()
    if player and #G.objs > 0 then sync_parts(player) end
    log("friend's body parts: " .. s)
end
-- Our character (coop8_my_look, the co-op menus' "Your character") for the friend: "look <key>" when it changes
-- (looked at every second; a joining game sends it too, like gparts: coop8_join.lua's ALLOW), and in the re-sync. The
-- friend's is put on their body here (update_look); a key this version doesn't know is Ethan.
-- In The Mercenaries it is whoever we play there, picked in the mode's own lobby (the game's player is pl1000 for Ethan, pl2001 for
-- Chris, pl4000 for Heisenberg, pl6000 for Lady Dimitrescu). my: our pick for the story; player: our player's name; stage: in a stage
-- of the mode? Pure.
local MODE_LOOKS = { pl2001 = "chris_gear", pl4000 = "heisenberg", pl6000 = "dimitrescu" }
function coop8_look_out(my, player, stage)
    if stage then return MODE_LOOKS[tostring(player):match("^pl%d+") or ""] or "ethan" end
    return coop8_look_by_key(my).key
end
local function look_out()
    local stage = coop8_mercs_stage ~= nil and coop8_mercs_stage() == true
    local pl = stage and get_player() or nil
    return coop8_look_out(coop8_my_look, pl and safe(pl.call, pl, "get_Name"), stage)
end
local look_t, look_sent = -100, nil
local function send_look(now)
    if now - look_t < 1 or not coop8_send_event then return end
    look_t = now
    local key = look_out()
    if key == look_sent then return end
    if coop8_join_allows and not coop8_join_allows("look " .. key) then return end
    look_sent = key
    coop8_send_event("look " .. key)
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_ghost_gen ~= GEN then return nil end
    return { "look " .. look_out() }
end
coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_ghost_gen ~= GEN then return end
    local key = text:match("^look (%S+)$")
    if not key then return end
    local c = coop8_look_by_key(key)
    if c.key ~= key then log("look: the friend's '" .. key .. "' isn't a character here: Ethan") end
    if c.key ~= (LOOK.pick or "ethan") then
        LOOK.pick, LOOK.failed = c.key, nil
        settle_look(get_player())
        log("look: the friend picked " .. c.name)
    end
end
-- Did our CoopNet start over since we last read coopnet_rx.txt (2026-12-05)? seen: the stamp ("@R <run>") of the
-- CoopNet we go by; run: this file's (nil from an older CoopNet, which writes none); ack: the newest event we've
-- handled; top: the newest event in this file (nil = none). Returns that, and the stamp to go by from now on. A new
-- stamp is a restart once we've handled any event; with no stamp to go by, a file whose events all lie below our ack
-- is one (its count started at 1 again). So a first stamp is taken only with events to judge it by, or with nothing
-- handled yet: one taken from a file with none, right after an older CoopNet restarted, made a bot miss every event
-- until the new count passed its old ack.
function coop8_ev_restarted(seen, run, ack, top)
    ack = ack or 0
    if run and seen then return run ~= seen and ack > 0, run end
    local restarted = top ~= nil and top < ack
    if run and (top ~= nil or ack == 0) then return restarted, run end
    return restarted, seen
end
-- One event to every script, with the friend it is from: h(text, from). Friends 2's and 3's come as "@2 <text>"; the
-- handlers get the text alone, with that friend the current one. Theirs reach the handlers only when their first word is
-- in coop8_ev_any (a body's, or the world's: what anybody may say) or, in the host's game, in coop8_ev_host (questions:
-- the host alone answers). The rest is the host's to say, and on a guest the host is friend 1. Each script adds its own.
coop8_ev_words(coop8_ev_any, "look gparts hello")
coop8_ev_words(coop8_ev_host, "joinsync")
function coop8_ev_from_ok(k, text)
    if k == 1 then return true end
    local w = text:match("^%S+") or ""
    return coop8_slots_on[k] == true and (coop8_ev_any[w] == true or (coop8_ev_host[w] == true and coop8_is_host_now()))
end
function coop8_ev_dispatch(text)
    local k, rest = text:match("^@([123]) (.*)$")
    k = tonumber(k) or 1
    if rest then text = rest end
    if not coop8_ev_from_ok(k, text) then return end
    if coop8_mercs_drops and coop8_mercs_drops(k, text) then return end       -- (of another run of The Mercenaries than ours)
    local was = coop8_use(k)
    for _, h in ipairs(coop8_event_handlers or {}) do
        local ok, err = pcall(h, text, k)
        if not ok then log("event handler error: " .. tostring(err)) end
    end
    coop8_use(was)
end
-- The friend's events not handled yet (evs: { n, text }, oldest first; ack: the newest handled), as many as fit in 4 ms of
-- this frame, one at least. Returns the ack, and whether some are left for the next frame (2026-12-23: the world check's
-- repairs take 8-11 ms each, and all that had come were handled at once: 27 ms in one frame).
function coop8_ev_some(evs, ack, handle, clock)
    local t0
    for _, e in ipairs(evs) do
        if e.n > (ack or 0) then
            local t = clock()
            if t0 and (t - t0 >= 0.004 or t < t0) then return ack, true end
            t0 = t0 or t
            ack = e.n
            pcall(handle, e)
        end
    end
    return ack, false
end
local function read_rx(now)
    pcall(watch_link, now)
    local text = coop8_link_read()
    if text == nil or text == last_rx_text then return end
    last_rx_text = text
    local in_s1, in_v, in_e = false, false, false          -- (the friend whose block it is: 1-3)
    local snap_lines, snap_seq, snap_time = {}, nil, nil
    local run, evs, top = nil, {}, nil
    local ids                                              -- who is in which slot ("@P", coop8_slots_take)
    if coop8_slot ~= 1 then coop8_use(1) end
    -- a friend's samples ("@S1"), taken once their block ends (coop8_ghost_s1_take)
    local s1 = {}
    local function restart()
        buf, offset = {}, nil
        rx_st.off_st = nil
        log("friend restarted: sample history cleared")
    end
    local function take(f)
        local s = { seq = f[1], t = f[2], px = f[3], py = f[4], pz = f[5], qx = f[6], qy = f[7], qz = f[8], qw = f[9],
            yaw = f[13] or 0, pitch = f[14] or 0,
            flags = math.floor(f[10]) }
        local o = now - s.t
        local before = offset
        rx_st.off_st = rx_st.off_st or {}
        offset = coop8_ghost_offset_step(rx_st.off_st, now, o)
        if before and offset < before - 0.2 and now - (rx_st.off_said or -100) > 30 then
            rx_st.off_said = now
            log(string.format("the friend's clock: their samples came %.2f s sooner than before (a clock that jumped, a load?): taken for %d s", before - offset, OFFSET_WINDOW))
        end
        buf[#buf + 1] = s
        s.recv = now
        coop8_friend_last = s
        last_arrival = now
    end
    -- (friends 2 and 3 only while listed: a slot nobody is in has nothing)
    local function s1_done()
        if #s1 > 0 and coop8_slots_on[in_s1] then
            coop8_use(in_s1)
            local ok, err = pcall(coop8_ghost_s1_take, rx_st, s1, restart, take)
            while #buf > 60 do table.remove(buf, 1) end
            coop8_use(1)
            if not ok then error(err, 0) end
        end
        s1 = {}
    end
    for line in text:gmatch("[^\n]+") do
        if line:sub(1, 1) == "@" then
            s1_done()
            if ids and not line:find("^@[RP]") and ids ~= coop8_slots_seen then coop8_slots_seen = ids coop8_slots_take(ids) end
            in_s1, in_v, in_e = tonumber(line:match("^@S([123])$") or nil) or false, (line == "@V"), tonumber(line:match("^@E([123])$") or nil) or false
            if in_e then snap_lines = {} end
            run = run or line:match("^@R (%d+)$")
            local pk, pid = line:match("^@P ([0-3]) (%S+)$")
            if pk then
                ids = ids or {}
                if pk ~= "0" then ids[tonumber(pk)] = pid elseif pid ~= "-" then coop8_my_id = pid end
            end
        elseif in_e then
            -- the friend's newest snapshot: "seq <n>", "t <their clock>", lines, "end"
            if line:sub(1, 4) == "seq " then snap_seq = tonumber(line:sub(5))
            elseif line:sub(1, 2) == "t " then snap_time = tonumber(line:sub(3))
            elseif line == "end" then
                if coop8_slots_on[in_e] then
                    coop8_use(in_e)
                    if coop8_snap_take(snap_taken, snap_seq, snap_time) then
                        for _, h in ipairs(coop8_snapshot_handlers or {}) do
                            if in_e == 1 or coop8_snapshot_any[h] then
                                local ok, err = pcall(h, snap_lines, snap_time, now, in_e)
                                if not ok then log("snapshot handler error: " .. tostring(err)) end
                            end
                        end
                    end
                    coop8_use(1)
                end
            else snap_lines[#snap_lines + 1] = line end
        elseif in_v then
            -- "<n>\t<arrival>\t<text>": a reliable event from the friend (Molded Together's channel), handled below
            -- (the "@V" block is the file's last), once the whole file has said whether our CoopNet started over
            local n, _, ev = line:match("^(%d+)\t([^\t]*)\t(.*)$")
            n = tonumber(n)
            if n then
                evs[#evs + 1] = { n = n, text = ev }
                if not top or n > top then top = n end
            end
        elseif in_s1 then
            local f = {}
            for w in line:gmatch("%S+") do f[#f + 1] = tonumber(w) end
            s1[#s1 + 1] = f
        end
    end
    s1_done()
    if ids and ids ~= coop8_slots_seen then coop8_slots_seen = ids coop8_slots_take(ids) end
    local restarted, keep = coop8_ev_restarted(coop8_ev_run, run, coop8_ev_ack, top)
    if restarted then
        log("CoopNet restarted (" .. (run and coop8_ev_run and ("its stamp " .. coop8_ev_run .. " -> " .. run)
            or ("its events end at " .. tostring(top) .. ", below our ack " .. tostring(coop8_ev_ack))) .. "): ack starts again")
        coop8_ev_ack = 0
        hello_due = "our link restarted"
    end
    coop8_ev_run = keep
    local rest
    coop8_ev_ack, rest = coop8_ev_some(evs, coop8_ev_ack, function(e) coop8_ev_ack = e.n coop8_ev_dispatch(e.text) end, os.clock)
    if rest then last_rx_text = nil end                          -- (the same text again next frame, for the others)
end

-- The offset (owner's friend 2026-12-20: "the lycans animations not being totally sync like they were playing an idle
-- animation for certain actions"): the smallest gap (our clock minus the friend's, at a sample's arrival) of the last
-- OFFSET_WINDOW s, in 1 s buckets. Before, the smallest ever, creeping up 0.5 ms a second: one sample with too small a gap
-- (a clock that jumped at a load or a hitch) pinned it for many minutes (bots after a long run: the drawn moment 0.3 s
-- past all the friend had sent, so a lycan's held grab poses were thrown away as they came and its copy played its own
-- clip, the friend's body its own clips too). A real drop is taken at once, a real rise within the window.
-- st: the caller's table; now: our clock; o: this sample's gap. Returns the offset (t_offset_window).
OFFSET_WINDOW = 10
function coop8_ghost_offset_step(st, now, o)
    local sec = math.floor(now)
    local b = st.b or {}
    st.b = b
    if b[sec] == nil or o < b[sec] then b[sec] = o end
    local m = nil
    for k, v in pairs(b) do
        if k <= sec - OFFSET_WINDOW then b[k] = nil
        elseif m == nil or v < m then m = v end
    end
    return m
end

local function nlerp(a, b, k)
    local d = a.qx * b.qx + a.qy * b.qy + a.qz * b.qz + a.qw * b.qw
    local s = d < 0 and -1 or 1
    local x, y, z, w = a.qx + (s * b.qx - a.qx) * k, a.qy + (s * b.qy - a.qy) * k, a.qz + (s * b.qz - a.qz) * k, a.qw + (s * b.qw - a.qw) * k
    local n = math.sqrt(x * x + y * y + z * z + w * w)
    return x / n, y / n, z / n, w / n
end
-- Friend's state at friend-clock time t (interpolated, or extrapolated up to EXTRAP past the newest sample).
local function sample_at(t)
    if #buf == 0 then return nil end
    if #buf == 1 or t <= buf[1].t then local s = buf[1] return s.px, s.py, s.pz, s.qx, s.qy, s.qz, s.qw, s.flags end
    for i = #buf, 2, -1 do
        local a, b = buf[i - 1], buf[i]
        if t >= a.t and t <= b.t then
            local k = (b.t > a.t) and (t - a.t) / (b.t - a.t) or 1
            local qx, qy, qz, qw = nlerp(a, b, k)
            return a.px + (b.px - a.px) * k, a.py + (b.py - a.py) * k, a.pz + (b.pz - a.pz) * k, qx, qy, qz, qw, b.flags
        end
    end
    local a, b = buf[#buf - 1], buf[#buf]
    local dt = math.min(t - b.t, EXTRAP)
    local span = math.max(b.t - a.t, 1e-3)
    return b.px + (b.px - a.px) / span * dt, b.py, b.pz + (b.pz - a.pz) / span * dt, b.qx, b.qy, b.qz, b.qw, b.flags
end

-- The friend's body is put in place before the game's late update, at this frame's moment on the draw clock: it moves
-- by what everything else moves by this frame, and is drawn this frame. (Until 2026-12-02 it was placed in re.on_frame,
-- after the frame's drawing was prepared, at os.clock: drawn a frame late, stepping unevenly - t_ghost_smooth.py; then
-- by the frame clock, which jumped at a stall - TGS_STALL=1.) re.on_frame decides whether it is placed (G.place).
local function place_body(now)
    if G.state ~= "ready" or not G.place or offset == nil or not G.rtr then return end
    local px, py, pz, qx, qy, qz, qw = sample_at(now - offset - DELAY)
    if not px then return end
    -- ease the rendered pose toward the sample; snap on a big jump (load, teleport) or the first frame
    local S = G.smooth
    local fdt = S and math.max(0, math.min(0.1, now - S.t)) or 0
    if not S or (px - S.x) ^ 2 + (pz - S.z) ^ 2 > SNAP_DIST * SNAP_DIST then
        S = { x = px, y = py, z = pz, qx = qx, qy = qy, qz = qz, qw = qw }
    else
        local kp, kr = 1 - math.exp(-fdt / POS_TAU), 1 - math.exp(-fdt / ROT_TAU)
        S.x, S.y, S.z = S.x + (px - S.x) * kp, S.y + (py - S.y) * kp, S.z + (pz - S.z) * kp
        S.qx, S.qy, S.qz, S.qw = nlerp(S, { qx = qx, qy = qy, qz = qz, qw = qw }, kr)
    end
    S.t, G.smooth = now, S
    G.rtr:call("set_Position", Vector3f.new(S.x, S.y + (G.lift or 0), S.z))     -- (a character's lift, COOP8_LOOKS)
    G.rtr:call("set_Rotation", Quaternion.new(S.qw, S.qx, S.qy, S.qz))   -- REFramework Quaternion.new is (w, x, y, z)
end
re.on_pre_application_entry("LateUpdateBehavior", coop8_guard("body place", function()
    if coop8_ghost_gen ~= GEN then return end
    -- not while a load or scene change runs, as for the aim bend and the pose: the body goes with a load (calls on it
    -- then throw), and this comes before re.on_frame sees our player gone and removes it (review 2026-12-02: placed in
    -- 722 frames of a load, t_ghost_load_place.py)
    if not get_player() or (coop8_in_play and not coop8_in_play()) then return end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then return end
    coop8_each_friend(function()
        local ok, err = pcall(place_body, coop8_draw_clock())
        if not ok and not G.place_err then G.place_err = true log("place error: " .. tostring(err)) end
    end)
end))

-- Friend k's things of this script (coop8_use); the rest of them: "body" below, at the end of the file
coop8_slot_data.ghost = {}
coop8_slot_swaps.ghost = function(from, to)
    local all = coop8_slot_data.ghost
    local o = all[from] or {}
    all[from] = o
    o.G, o.LOOK, o.CLOSE, o.same, o.buf, o.rx_st, o.offset, o.arrival, o.snap = G, LOOK, CLOSE, same_move.was, buf, rx_st, offset, last_arrival, snap_taken
    o.last = coop8_friend_last
    local s = all[to]
    if not s then
        s = { G = { objs = {}, state = "none" }, LOOK = { key = "ethan", res = {} }, CLOSE = {}, same = false, buf = {},
            rx_st = { seq = -1, t = -1e9 }, arrival = -1e9, snap = {} }
        all[to] = s
    end
    G, LOOK, CLOSE, same_move.was, buf, rx_st, offset, last_arrival, snap_taken = s.G, s.LOOK, s.CLOSE, s.same, s.buf, s.rx_st, s.offset, s.arrival, s.snap
    coop8_friend_last = s.last
end
-- friend k's samples only (another player in the slot, or nobody): their clock and count aren't the old one's
function coop8_ghost_forget_samples()
    buf, rx_st, offset, last_arrival, snap_taken, coop8_friend_last = {}, { seq = -1, t = -1e9 }, nil, -1e9, {}, nil
end
-- Who is in which slot, from coopnet_rx.txt ("@P <k> <id>" for each friend CoopNet links to, "@P 0 -" always; nil: an
-- older CoopNet, one friend).
-- Another id in a slot: everything of the one before goes. Friends 2 and 3: here while listed.
function coop8_slots_take(ids)
    if not ids then return end
    for k = 1, 3 do
        local id, had = ids[k], coop8_slot_ids[k]
        if id ~= had and not (k == 1 and id == nil) then      -- (friend 1's id stays known while they are away)
            if k == 1 then
                if had and id then
                    log("friend 1 is another player now: the old one's things let go")
                    local was = coop8_use(1)
                    for _, f in pairs(coop8_slot_drops) do pcall(f, 1) end
                    coop8_use(0)                              -- (nobody's: friend 1's are put away, thrown out, and start afresh)
                    for _, d in pairs(coop8_slot_data) do d[1] = nil end
                    coop8_use(1)
                    for _, d in pairs(coop8_slot_data) do d[0] = nil end
                    coop8_use(was)
                end
            else
                if coop8_slots_on[k] then
                    local was = coop8_use(k)
                    log(id and "another player now" or "gone")
                    for _, f in pairs(coop8_slot_drops) do pcall(f, k) end
                    coop8_use(was)
                    coop8_slots_on[k] = nil
                    for _, d in pairs(coop8_slot_data) do d[k] = nil end
                end
                if id then coop8_slots_on[k] = true log("friend " .. k .. " is here (" .. id .. ")") end
            end
            coop8_slot_ids[k] = id
        end
    end
end
coop8_slot_drops.ghost = function(k) coop8_slot_hello[k] = nil destroy_ghost() pcall(release_look_files) end

-- Per frame ---------------------------------------------------------------------------------------------------
local status_t = 0   -- (unused since first person works, 2026-11-29)
local now_err_t = -1
local RX_HZ, rx_t = 30, -1
re.on_frame(function()
    if coop8_ghost_gen ~= GEN then return end
    local ok, err = pcall(function()
        local now = coop8_frame_clock()
        local player = get_player()
        if not player then
            coop8_each_friend(function() if G.state ~= "none" then destroy_ghost() end end)
            for _, st in pairs(coop8_slot_hello) do st.was = nil end
            friend_was_here, our_load = false, true       -- loading: hello again once back (see watch_link)
            return
        end
        coop8_each_friend(function() if G.root then coop8_ghost_there() end end)
        local oks, errs = pcall(update_self, player, now)
        if not oks and not SELF.err then SELF.err = true log("our character error: " .. tostring(errs)) end
        -- (2026-11-28, profile) Opening a file costs ~0.7 ms here (fs.read or io.open alike), the most expensive
        -- thing the mod did: coopnet_rx.txt was read every frame. It is read RX_HZ times a second (the friend sends
        -- SEND_HZ), and not on a frame that has just written coopnet_tx.txt unless a read is overdue.
        local wrote = send_state(player, now)
        pcall(send_parts, player, now)
        pcall(send_look, now)
        -- (2026-12-22: kept open, a look costs nothing: every frame, so what the friend sent is here up to 33 ms sooner)
        if coop8_link.r or (now - rx_t >= 1 / RX_HZ and (not wrote or now - rx_t >= 2 / RX_HZ)) then
            rx_t = now
            read_rx(now)
        end
        coop8_each_friend(coop8_ghost_friend_frame, player, now)
    end)
    if not ok and now_err_t ~= math.floor(os.clock()) then
        now_err_t = math.floor(os.clock())
        log("frame error: " .. tostring(err))
    end
end)
-- One friend's body, each frame (the current friend's)
function coop8_ghost_friend_frame(player, now)
        if G.state == "none" then
            -- (friends 2 and 3: one body made at a time, half a second apart - each costs the game a frame)
            if coop8_slot > 1 and now - (coop8_ghost_built_t or -100) < 0.5 and now >= (coop8_ghost_built_t or -100) then return end
            if coop8_ghost_build_ok(#buf, coop8_settled == nil or coop8_settled(now)) then coop8_ghost_built_t = now build_ghost(player) end
            return
        end
        if G.state == "waiting_clip" then
            local active = tonumber(safe(G.motion.call, G.motion, "getActiveMotionBankCount") or 0) or 0
            if active > 0 then
                play(CLIP.stand)
                local endf = G.layer and tonumber(safe(G.layer.call, G.layer, "get_EndFrame") or 0) or 0
                if endf > 0 then
                    G.state = "ready"; log("ghost ready (clip bound)")
                    -- the arms' pose asked for while the clip lists weren't in yet found nothing: asked again (review
                    -- 2026-12-21: the friend stood with the gun hanging until their next pose)
                    if G.upper_req then G.upper_clip = nil pcall(coop8_ghost_upper, G.upper_req) end
                elseif now - (G.clip_t or 0) > 0.5 then
                    -- First person: the clip lists aren't in memory yet (nothing else uses them) and the first
                    -- request finds nothing (2026-11-29: clip 10, EndFrame 0): ask again until one binds.
                    G.cur_clip = nil
                    if coop8_ghost_bind_giveup(G.t_build, now) then
                        log("stand clip never bound: built again"); destroy_ghost()
                    end
                end
            elseif now - G.t_build > 20 then
                log("animation bank never loaded: removing the ghost"); destroy_ghost()
            end
            return
        end

        -- the friend's character: their files asked for, and the body built again as them once loaded
        -- (a failure is logged with where it happened, and again when it changes or every 30 s: logged once, then
        -- failing quietly every frame, it left every later pick unbuilt, 2026-11-30)
        local okl, errl = xpcall(update_look, debug and debug.traceback or tostring, now, player)
        if not okl and (errl ~= LOOK.err or now - (LOOK.err_t or -100) > 30) then
            LOOK.err, LOOK.err_t = errl, now
            log("look error: " .. tostring(errl))
        end
        if G.state ~= "ready" then return end           -- (being built again)
        local okf, errf = pcall(start_face, now)
        if not okf and not G.face_err then G.face_err = true log("face error: " .. tostring(errf)) end
        local okh, errh = pcall(tint_hair, G.hair, now)
        if not okh and not G.hair_err then G.hair_err = true log("hair error: " .. tostring(errh)) end

        -- ready: place and animate
        G.place = false
        if offset == nil or now - last_arrival > HIDE_AFTER then
            set_drawn(false) G.smooth = nil
            -- the friend's link went quiet: whatever action they were in is over here (the re-sync on their return
            -- sends the one they are in then)
            G.ext, G.ext_playing, G.legs_action, G.legs_hold = nil, nil, nil, nil
            return
        end
        -- A cutscene here shows its own Ethan (handcuffed, carried...): a second, free-standing Ethan in the shot
        -- looked wrong (owner, 2026-11-27). The friend's body is hidden until the cutscene is over.
        if coop8_scene_ours and coop8_scene_ours(now) then set_drawn(false) G.smooth = nil return end
        if coop8_ghost_show == false then set_drawn(false) return end      -- co-op menu: friend's body hidden
        local dnow = coop8_draw_clock()                -- (the moment the body is drawn at: see coop8_draw_clock_step)
        local px, py, pz, qx, qy, qz, qw, flags = sample_at(dnow - offset - DELAY)
        if not px then return end
        -- ... and while a cutscene runs in the FRIEND's game (owner 2026-11-29: hide the body in scenes so it never
        -- blocks anything; before, it stood frozen in the second before the scene started here too)
        if coop8_ghost_hide_for_scene(flags, false) then set_drawn(false) G.smooth = nil return end
        G.place = true                                  -- placed before the late update from the next frame on
        if not G.smooth then place_body(dnow) end       -- (shown again: in place before it is drawn)
        -- too close to see, or both in one scripted move: hidden, still placed and animated
        set_drawn(not too_close_now(player, px, py, pz) and not same_move.now(player))
        -- Clip choice (Molded Together auto_animate), at most every DECIDE_EVERY s.
        if now - (G.decide_t or 0) < DECIDE_EVERY then return end
        G.decide_t = now
        local rt = dnow - offset - DELAY
        local ax, _, az = sample_at(rt + LOOKAHEAD)
        local bx, _, bz = sample_at(rt + LOOKAHEAD - 0.12)
        local vx, vz = 0, 0
        if ax and bx then vx, vz = (ax - bx) / 0.12, (az - bz) / 0.12 end
        G.speed = (G.speed or 0) * 0.3 + math.sqrt(vx * vx + vz * vz) * 0.7   -- light smoothing
        G.moving = (G.moving and G.speed > MOVE_STOP) or (G.speed > MOVE_START)
        local has = (flags & F_VALID) ~= 0
        local crouch = has and (flags & F_CROUCH) ~= 0
        local stance, want, ref
        if not G.moving then
            stance, want, G.dir = crouch and "crouch" or "stand", crouch and CLIP.crouch or CLIP.stand, nil
        else
            local jog = (has and not crouch and (flags & F_WALK) == 0) or (not has and G.speed > JOG_SPEED)
            if not crouch and G.stance == "jog" and not jog then
                G.walk_t = G.walk_t or now
                if now - G.walk_t < STANCE_HOLD then jog = true end          -- not yet (STANCE_HOLD)
            else G.walk_t = nil end
            -- direction of travel relative to facing: characters face +Z and their right-hand side is -X
            -- (Molded Together's note; v3 used +X as right and played the side-walks mirrored: planted toes slid
            -- ~2 m/s against the travel, run 34)
            local fx, fz = 2 * (qx * qz + qw * qy), 1 - 2 * (qx * qx + qy * qy)
            local rx, rz = -(1 - 2 * (qy * qy + qz * qz)), -(2 * (qx * qz - qw * qy))
            local fwd, side = vx * fx + vz * fz, vx * rx + vz * rz
            local cand = math.abs(fwd) >= math.abs(side) and (fwd >= 0 and "F" or "B") or (side >= 0 and "R" or "L")
            -- near a diagonal keep the current direction unless the new axis clearly wins (25%)
            local old = G.dir
            if old and old ~= cand then
                local old_axis = (old == "F" or old == "B") and math.abs(fwd) or math.abs(side)
                local new_axis = (cand == "F" or cand == "B") and math.abs(fwd) or math.abs(side)
                if new_axis < old_axis * 1.25 then cand = old end
            end
            G.dir = cand
            stance = crouch and "crouch" or (jog and "jog" or "walk")
            local set = crouch and CLIP.crouch_walk or (jog and CLIP.jog or CLIP.walk)
            want, ref = set[cand], (crouch and REF.crouch_walk or (jog and REF.jog or REF.walk))[cand]
        end
        -- The friend's attack / guard on the whole body (coop8_weapons.lua "wlegs"): a knife slash plays on the
        -- player's layer 0 too (2150/2151 with bank type 30, 2026-11-27), so the legs step with it. While it lasts,
        -- the walking clips wait until the friend's game says it's over ("wext -" / "wjack -" / "wlegs -"). The
        -- sender only sends changes, so there is no time limit (playtest 2026-11-29: a 6 s crawl under barbed wire
        -- and a 9 s cold reaction were cut off at the old 5 s / 3 s limits, and looked choppy in both games).
        if G.ext and G.layer then
            local key = G.ext.bank * 100000 + G.ext.clip
            if G.ext_playing ~= key then
                -- on once our bank has the clip (the list may still be loading: asked again every 0.25 s); the body
                -- keeps its own clips meanwhile - put on before, it held no pose
                local e = G.ext
                if not e.ready and now >= (e.try_t or 0) then
                    e.try_t = now + 0.25
                    local db = safe(G.motion.call, G.motion, "getDynamicMotionBank", 0)
                    e.ready = db ~= nil and safe(db.call, db, "hasDynamicMotion", e.bank, e.clip, 0) == true
                    if not e.ready and not e.slow and now - (G.ext_t or now) > 3 then
                        e.slow = true
                        log(string.format("the friend's clip %d (bank %d) isn't in after 3 s: %s", e.clip, e.bank,
                            tostring(G.slot0 and G.slot0.path)))
                    end
                end
                if e.ready and pcall(G.change.call, G.change, G.layer, e.bank, e.clip, 0.0, 4.0, 2, 0) then
                    -- a list that took a while to load: on from where the friend is in the clip, not from its start
                    local at = coop8_ghost_ext_start(os.clock() - (G.ext_t or os.clock()), DELAY, safe(G.layer.call, G.layer, "get_EndFrame"))
                    if at > 0 then safe(G.layer.call, G.layer, "set_Frame", at + 0.0) end
                    G.ext_playing, G.cur_clip, G.stance = key, -1, "outside"
                end
            end
            if G.ext_playing == key then
                safe(G.layer.call, G.layer, "set_Speed", 1.0)
                return
            end
        end
        G.ext_playing = nil
        if G.legs_action then
            if G.cur_clip ~= G.legs_action then
                play(G.legs_action, G.legs_blend or 4.0, G.legs_curve, G.legs_mode) G.stance = "action"
                -- not a playable clip here (a blend tree, or missing from our bank): forget it, keep walking - or, a
                -- type-0 clip kept under the weapon's type (coop8_ghost_legs), try it under type 0 next time round
                local id = G.layer and safe(G.layer.call, G.layer, "get_MotionID")
                if id == nil or id >= 4294967295 then
                    if G.legs_bt0 then
                        G.legs_bt0 = nil
                        use_bank_for(0)         -- (a character's own bank without type 0: Ethan's, as before)
                        if safe(G.motion.call, G.motion, "get_TargetBankType") ~= 0 then
                            safe(G.motion.call, G.motion, "set_TargetBankType", 0)
                            safe(G.motion.call, G.motion, "setupMotionBank")
                        end
                        G.upper_clip, G.cur_clip, G.upper_rebank = nil, nil, true
                        -- the arms' clip again on the clips set up (under type 0; the layer goes off if it has none
                        -- there): left as it was, the layer kept its weight with nothing valid on it (review 2026-12-01)
                        if G.upper_req then coop8_ghost_upper(G.upper_req) end
                    else G.legs_action, G.cur_clip = nil, nil end
                end
            end
            if G.layer then
                if G.legs_hold then
                    safe(G.layer.call, G.layer, "set_Frame", G.legs_hold + 0.0)
                    safe(G.layer.call, G.layer, "set_Speed", 0.0)
                else safe(G.layer.call, G.layer, "set_Speed", 1.0) end
            end
            return
        end
        if want ~= G.cur_clip then
            local stance_changed = stance ~= G.stance
            if stance_changed or now - (G.clip_t or 0) >= MIN_HOLD then
                play(want, stance_changed and BLEND_STANCE or BLEND_DIR)
                G.stance = stance
            end
        end
        -- feet speed follows ground speed a little (less sliding), within limits
        if G.layer then
            local rate = (ref and G.moving) and math.max(RATE_MIN, math.min(RATE_MAX, G.speed / ref)) or 1.0
            safe(G.layer.call, G.layer, "set_Speed", rate)
        end
end

log("loaded (generation " .. GEN .. ")")

-- Aim up / down (2026-11-27): while the friend holds or aims a gun (our layer 1 is on), their body bends at the spine
-- by their camera's pitch, so the arms and the gun point where they aim. Written last before drawing
-- (PrepareRendering), from this frame's animated pose: Molded Together's head-look v3 (RE7, coop_dummy.lua) - each
-- joint = its calculated local rotation turned by its share of one rotation about the body's right axis, taken
-- into its parent's space. Nothing accumulates (the base is the animation's fresh pose every frame).
local BEND = { { "Spine_0", 0.25 }, { "Spine_1", 0.3 }, { "Spine_2", 0.3 }, { "Neck_0", 0.15 } }
coop8_ghost_pitch_sign = coop8_ghost_pitch_sign or -1     -- measured with the bot (see NOTES.md)
-- (2026-11-29) Only while the friend AIMS, and about the body's side axis. Owner: "when the player moves the mouse up
-- the body leans left and when they move it down the body leans right" - the bend turned about the front-to-back axis
-- (bot A, the friend's pitch 0.8: head 0.28 m to the side) and ran whenever a weapon was in hand, so a third-person
-- friend's camera (~19 degrees down while just walking: bot A sent -0.33) kept both bodies leaning. A third-person
-- body doesn't follow the camera when it isn't aiming either. Aim poses (both lists): ReadyToAim 2100, AimIdle 2101,
-- AimToReady 2102, AimIdleSp 2106, AimMove 2130, the knife's aimed stab 2152, AimAttack / AttackLToAim 2153.
local AIM_POSES = { [2100] = true, [2101] = true, [2102] = true, [2106] = true, [2130] = true, [2152] = true, [2153] = true }
-- The axes are the BODY's own (model space): Motion.getWorldRotation, the parent rotation the turn is taken into, is
-- relative to the body (bot A 2026-11-29: the hip reads ~identity while the joint's real world rotation carries the
-- body's facing). The axis used to be built from the body's world rotation, so it was right only for a body facing
-- world +Z: facing 90 degrees off, "pitch" became a sideways tilt (the lean, which way depending on where the friend
-- faced - and why a test on 2026-11-27 picked the wrong axis). Side axis = model +X, up axis = model +Y.
-- Not aiming, the friend's look turns only the HEAD, like a third-person player's own (owner: "the body shouldn't move
-- when the character moves their mouse only the head like in the native third person mode"): Neck_1 and Head by
-- the friend's look yaw / pitch (from their body, CoopNet's lookYaw / lookPitch), up to LOOK_YAW_MAX / LOOK_PITCH_MAX;
-- a look further round than LOOK_BEHIND (the camera in front, looking back at them) lets the head go back to rest.
local LOOK = { { "Neck_1", 0.45 }, { "Head", 0.55 } }
local LOOK_YAW_MAX, LOOK_PITCH_MAX, LOOK_BEHIND = 1.2, 0.6, 1.75
local bend = { list = nil, pitch = 0, err = false, root = nil, retry_t = 0 }
local look = { list = nil, yaw = 0, pitch = 0 }
local function qm(a, b)
    return { w = a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z, x = a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
        y = a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, z = a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w }
end
local function joints_of(spec, what)
    local m, tr = G.motion, G.rtr
    local list = {}
    for _, e in ipairs(spec) do
        local j = safe(tr.call, tr, "getJointByName", e[1])
        local h = j and safe(j.call, j, "get_NameHash")
        local idx = h and safe(m.call, m, "getJointIndexByNameHash", h)
        if j and idx and idx >= 0 then list[#list + 1] = { j = j, idx = idx, share = e[2] } end
    end
    log(what .. ": " .. #list .. " joints")
    return list
end
-- turn each joint of list by its share of D(share) (a model-space rotation), taken into its parent's space; false when
-- a joint can't be turned (its body is gone): the caller looks the joints up again
local function turn(list, D_of)
    local m = G.motion
    for _, e in ipairs(list) do
        local ok = pcall(function()
            local D = D_of(e.share)
            local pw = m:call("getWorldRotation", m:call("getParentJointIndex", e.idx))
            local al = m:call("getCalculatedLocalRotation", e.idx)
            local P = { w = pw.w, x = pw.x, y = pw.y, z = pw.z }
            local n = qm(qm(qm({ w = P.w, x = -P.x, y = -P.y, z = -P.z }, D), P), { w = al.w, x = al.x, y = al.y, z = al.z })
            e.j:call("set_LocalRotation", Quaternion.new(n.w, n.x, n.y, n.z))
        end)
        if not ok then return false end
    end
    return true
end
local function about(ax, ay, az, ang)
    local sh = math.sin(ang / 2)
    return { w = math.cos(ang / 2), x = ax * sh, y = ay * sh, z = az * sh }
end
local function apply_bend()
    if coop8_ghost_gen ~= GEN or G.state ~= "ready" or not G.shown or not G.motion then bend.list, look.list = nil, nil return end
    -- The joint lists belong to the body they were taken from. A load here builds the friend's body again, and this
    -- doesn't run during a load (PrepareRendering waits for play), so the body is compared, as the blink does: v0.4.2
    -- turned the old body's joints after every load, "set_LocalRotation" thrown ~120 times a second and the head
    -- still, until the friend restarted (bots, 2026-11-30, t_look_after_load.py).
    if bend.root ~= G.root then bend.list, look.list, bend.root = nil, nil, G.root end
    local now = os.clock()
    if now < bend.retry_t then return end                -- a joint failed: look again in a moment, not every frame
    if coop8_ghost_pose_active and coop8_ghost_pose_active() then return end
    local s = coop8_friend_last
    -- aiming: the spine, by the look pitch, about the body's side axis - as much as the arms' aim shows (it fades in and
    -- out: review 2026-12-01, the bend went on and off at once while the arms took 0.3 s), the head's look the rest
    local on = G.upper_clip or G.upper_off_clip
    local aim_w = (on ~= nil and AIM_POSES[on] == true) and math.max(0, math.min(1, G.upper_w or 0)) or 0
    local want = ((aim_w > 0 and s and s.pitch) or 0) * aim_w
    want = math.max(-1.1, math.min(1.1, want))
    bend.pitch = bend.pitch + (want - bend.pitch) * 0.35
    if math.abs(bend.pitch) >= 0.01 then
        bend.list = bend.list or joints_of(BEND, "aim bend")
        local sx, sz = 1, 0
        if coop8_ghost_bend_axis == "z" then sx, sz = 0, 1 end
        if not turn(bend.list, function(share) return about(sx, 0, sz, coop8_ghost_pitch_sign * bend.pitch * share) end) then
            bend.list, bend.retry_t = nil, now + 1.0
            return
        end
    end
    -- not aiming: the head, by the look yaw and pitch
    local hy, hp = 0, 0
    if aim_w < 1 and s and math.abs(s.yaw or 0) <= LOOK_BEHIND then
        hy = math.max(-LOOK_YAW_MAX, math.min(LOOK_YAW_MAX, s.yaw or 0)) * (1 - aim_w)
        hp = math.max(-LOOK_PITCH_MAX, math.min(LOOK_PITCH_MAX, s.pitch or 0)) * (1 - aim_w)
    end
    look.yaw = look.yaw + (hy - look.yaw) * 0.25
    look.pitch = look.pitch + (hp - look.pitch) * 0.25
    if math.abs(look.yaw) + math.abs(look.pitch) >= 0.01 then
        look.list = look.list or joints_of(LOOK, "head look")
        local ok = turn(look.list, function(share)
            return qm(about(0, 1, 0, look.yaw * share), about(1, 0, 0, coop8_ghost_pitch_sign * look.pitch * share))
        end)
        if not ok then look.list, bend.retry_t = nil, now + 1.0 end
    end
end
coop8_ghost_bend_state = function() return bend, look end

-- A character's coat flare (COOP8_LOOKS flare): each strand's bone turned outward from the hip, in world space, about
-- the axis across the strand and the outward direction; after the animation and the chains, like the head look.
local flare = { err = false, g = {}, s = {} }
local function flare_on(st, root, rtr, f)
    if st.root ~= root then
        st.root, st.list, st.hip = root, {}, safe(rtr.call, rtr, "getJointByName", "Hip")
        for s = 0, 9 do
            local j1 = safe(rtr.call, rtr, "getJointByName", "coat_" .. s .. "_" .. f[1])
            local j2 = safe(rtr.call, rtr, "getJointByName", "coat_" .. s .. "_" .. (f[1] + 1))
            if j1 and j2 then st.list[#st.list + 1] = { j1, j2 } end
        end
        log("coat flare: " .. #st.list .. " strands")
    end
    if not st.hip then return end
    local h = st.hip:call("get_Position")
    local half = math.rad(f[2]) / 2
    for _, e in ipairs(st.list) do
        local p1, p2 = e[1]:call("get_Position"), e[2]:call("get_Position")
        local ox, oz = p1.x - h.x, p1.z - h.z
        local vx, vy, vz = p2.x - p1.x, p2.y - p1.y, p2.z - p1.z
        local ax, ay, az = vy * oz, vz * ox - vx * oz, -vy * ox          -- v x o, o = (ox, 0, oz)
        local al = math.sqrt(ax * ax + ay * ay + az * az)
        -- (playtest 2026-12-05, owner: "whenever you're paused as Chris his jacket starts flaring up") the turn goes on
        -- top of what the animation and the chains left; paused, they leave the joint as we turned it, and turning it
        -- again every frame flared the coat further and further. A strand whose joint still holds our last turn (its
        -- local turn: the body may have moved under it) is left alone.
        local lq, w = al > 1e-6 and e[1]:call("get_LocalRotation"), e.w
        if lq and not (w and math.abs(lq.w - w.w) + math.abs(lq.x - w.x) + math.abs(lq.y - w.y) + math.abs(lq.z - w.z) < 1e-5) then
            local s = math.sin(half) / al
            local q = e[1]:call("get_Rotation")
            local n = qm({ w = math.cos(half), x = ax * s, y = ay * s, z = az * s }, { w = q.w, x = q.x, y = q.y, z = q.z })
            e[1]:call("set_Rotation", Quaternion.new(n.w, n.x, n.y, n.z))
            local r = e[1]:call("get_LocalRotation")
            e.w = r and { w = r.w, x = r.x, y = r.y, z = r.z } or nil
        end
    end
end
coop8_ghost_flare_on = flare_on                     -- (dev test t_flare_pause)
local function apply_flare()
    if coop8_ghost_gen ~= GEN then return end
    coop8_each_friend(function()
        if G.state == "ready" and G.shown and G.rtr and G.flare then flare_on(flare.g, G.root, G.rtr, G.flare) end
    end)
    local c = SELF.key and coop8_look_by_key(SELF.key)
    if c and c.flare and SELF.rtr and not SELF.in_scene then
        -- our parts are on our player and go with it at a load, a frame before the loop sees it go (t_load_quiet.py:
        -- one via.Joint.get_Position exception): only while the game's player is still the one they were made on
        local p = get_player()
        if p and safe(p.get_address, p) == SELF.player then flare_on(flare.s, SELF.objs[1], SELF.rtr, c.flare) end
    end
end

-- A coat on a chain (COOP8_LOOKS part_chain; owner 2026-12-05, from the friend's video: "it looks like cloth physics for
-- hiesenberg isn't working properly"). The chain moves the coat part's bones, but the body's own mesh has the same
-- coat bones, and the coat part follows the body's bones (SameJointsConstraint): drawn, the chain's work was gone and
-- the coat hung stiff from the waist like a tube (bots: the coat part's bones never 1 mm from the body's on a fast
-- turn; t_coat_follow.py). So just before drawing, the body's coat bones take the chain's turns of the coat part's
-- coat_N_2..4. The body's own are put back each frame (by its Motion; bots: a 30 degree turn of one gone a frame later),
-- so this never builds on itself, and paused it writes the same again. The gallery chain has no nodes for the
-- front-left strands: they stood out stiff in front while the others swung, a flap. They follow the front-right ones,
-- mirrored across the body. Before the flare (which turns each strand's top bone, and the rest with it). (One local:
-- this file's main chunk is at Lua's 200.)
local coat = { err = false, g = {}, s = {}, MIRROR = { { 0, 9 }, { 1, 8 } } }   -- MIRROR: { strand, the strand it mirrors }
coop8_ghost_coat = coat                             -- (dev test t_coat_still)
function coat.part_of(c)
    local best
    for i in pairs(c and c.part_chain or {}) do if not best or i < best then best = i end end
    return best
end
function coat.setup(st, root, part)
    local rtr, ctr = root:call("get_Transform"), part:call("get_Transform")
    st.root, st.part, st.rtr, st.copy, st.mirror = root, part, rtr, {}, {}
    local function j(tr, s, k) return safe(tr.call, tr, "getJointByName", "coat_" .. s .. "_" .. k) end
    local mirrored = {}
    for _, m in ipairs(coat.MIRROR) do mirrored[m[1]] = true end
    for s = 0, 9 do
        if not mirrored[s] then
            for k = 2, 4 do
                local a, b = j(rtr, s, k), j(ctr, s, k)
                if a and b then st.copy[#st.copy + 1] = { a, b } end
            end
        end
    end
    for _, m in ipairs(coat.MIRROR) do
        -- both strands' joints from the top, as far as both go (Heisenberg's coat_N_1..5, Chris's coat_N_1..4); the
        -- bones turned are the ones with a joint after them (e.last: 4 for Heisenberg, 3 for Chris)
        local e, n = { dst = {}, src = {}, sim = {}, dlp = {}, slp = {} }, 0
        for k = 1, 5 do
            local a, b = j(rtr, m[1], k), j(rtr, m[2], k)
            if not (a and b) then break end
            e.dst[k], e.src[k], n = a, b, k
        end
        e.last = n - 1
        local ok = e.last >= 2
        for k = 2, e.last do e.sim[k] = j(ctr, m[2], k) ok = ok and e.sim[k] ~= nil end
        if ok then
            -- each bone's way and length in its joint's own frame: the next joint's place there
            for k = 3, n do e.dlp[k], e.slp[k] = e.dst[k]:call("get_LocalPosition"), e.src[k]:call("get_LocalPosition") end
            st.mirror[#st.mirror + 1] = e
        end
    end
    log(string.format("coat: %d bones follow the chain, %d strands mirrored", #st.copy, #st.mirror))
end
-- q at unit length (nil for a turn of no length, or not a number). Paused, nothing puts the coat's bones back between
-- frames, and the mirror below starts from what it wrote itself: the engine's turns are a hair off unit length (1e-7),
-- and that grew with every paused frame until Heisenberg's coat was drawn 10^38 m away, then NaN (bots 2026-12-05,
-- t_coat_pause.py; t_coat_still)
function coat.unit(q)
    local n = q and math.sqrt(q.w * q.w + q.x * q.x + q.y * q.y + q.z * q.z)
    if not (n and n > 1e-6 and n < 1e6) then return nil end
    return Quaternion.new(q.w / n, q.x / n, q.y / n, q.z / n)
end
-- the turn taking way a to way b (nil for none, or for opposite ways)
function coat.arc(a, b)
    local la, lb = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z), math.sqrt(b.x * b.x + b.y * b.y + b.z * b.z)
    if la < 1e-6 or lb < 1e-6 then return nil end
    local ax, ay, az, bx, by, bz = a.x / la, a.y / la, a.z / la, b.x / lb, b.y / lb, b.z / lb
    local w = 1 + ax * bx + ay * by + az * bz
    if w < 1e-4 then return nil end
    local cx, cy, cz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
    local n = math.sqrt(w * w + cx * cx + cy * cy + cz * cz)
    return Quaternion.new(w / n, cx / n, cy / n, cz / n)
end
function coat.follow(st)
    for _, e in ipairs(st.copy) do e[1]:call("set_LocalRotation", e[2]:call("get_LocalRotation")) end
    if #st.mirror == 0 then return end
    local qb = st.rtr:call("get_Rotation")
    local qbi = qb:conjugate()
    for _, e in ipairs(st.mirror) do
        -- the strand it mirrors, as the chain turned it (its top bone isn't the chain's: as the body has it); each
        -- bone's way in the body's frame, across the body
        local R, want = e.src[1]:call("get_Rotation"), {}
        for k = 2, e.last do
            R = R * e.sim[k]:call("get_LocalRotation")
            local v = qbi * (R * e.slp[k + 1])
            want[k] = qb * Vector3f.new(-v.x, v.y, v.z)
        end
        -- this strand's bones turned to those ways, from the top
        local P = coat.unit(e.dst[1]:call("get_Rotation"))
        for k = 2, e.last do
            if not P then break end
            local C = P * e.dst[k]:call("get_LocalRotation")
            local d = coat.arc(C * e.dlp[k + 1], want[k])
            local N = coat.unit(d and d * C or C)
            local L = N and coat.unit(P:conjugate() * N)
            if not L then break end
            e.dst[k]:call("set_LocalRotation", L)
            P = N
        end
    end
end
function coat.apply()
    if coop8_ghost_gen ~= GEN then return end
    coop8_each_friend(function()
        if G.state == "ready" and G.shown and G.root then
            local i = coat.part_of(coop8_look_by_key(G.look_key))
            local part = i and G.objs[i]
            if part then
                if coat.g.root ~= G.root or coat.g.part ~= part then coat.setup(coat.g, G.root, part) end
                coat.follow(coat.g)
            end
        end
    end)
    local i = coat.part_of(SELF.key and coop8_look_by_key(SELF.key))
    if i and SELF.rtr and SELF.objs[i] and not SELF.in_scene then
        -- (as the flare: only while the game's player is still the one our parts were made on)
        local p = get_player()
        if p and safe(p.get_address, p) == SELF.player then
            if coat.s.root ~= SELF.objs[1] or coat.s.part ~= SELF.objs[i] then coat.setup(coat.s, SELF.objs[1], SELF.objs[i]) end
            coat.follow(coat.s)
        end
    end
end

-- Blinking (2026-11-29, owner: "can you also add blinking onto the character"). Third-person Ethan's Face object plays
-- the facial bank's idle loop (ch01_1000_Facial.motbank, clip 0 FacialBasic_Idle_Loop), and its eyelids blink about
-- every 2-3 s: upper lids ~1 cm down, lower lids ~4 mm up (local to Head; read on bot A's own face). Our body's face
-- part only follows the body's joints, so its eyes never closed - and a Motion added to it played that clip without
-- moving its joints (bot B). So the blink is drawn here, like the head look: the four eyelids between those open and
-- closed places, a quick close (BLINK_CLOSE s) and open (BLINK_OPEN s) every 2-5 s.
local LIDS = {
    { "L_UpperEyelid", { 0.0260, 0.0635, 0.1075 }, { 0.0248, 0.0531, 0.1075 } },
    { "R_UpperEyelid", { -0.0330, 0.0615, 0.1040 }, { -0.0332, 0.0517, 0.1039 } },
    { "L_LowerEyelid", { 0.0280, 0.0515, 0.1045 }, { 0.0279, 0.0549, 0.1063 } },
    { "R_LowerEyelid", { -0.0345, 0.0505, 0.1025 }, { -0.0340, 0.0543, 0.1033 } },
}
local BLINK_CLOSE, BLINK_OPEN = 0.06, 0.11
local blink = { list = nil, root = nil, next_t = nil, start = nil, err = false }
local function apply_blink(now)
    if coop8_ghost_gen ~= GEN or G.state ~= "ready" or not G.shown or not G.root then return end
    if blink.root ~= G.root then blink.list, blink.root = nil, G.root end
    if blink.list == nil then
        local list = {}
        for _, go in ipairs(G.objs) do
            if safe(go.call, go, "get_Name") == "coop8_friend_Face" then
                local tr = safe(go.call, go, "get_Transform")
                for _, l in ipairs(LIDS) do
                    local j = tr and safe(tr.call, tr, "getJointByName", l[1])
                    if j then list[#list + 1] = { j = j, open = l[2], closed = l[3] } end
                end
            end
        end
        blink.list = list
        log("blink: " .. #blink.list .. " eyelids")
    end
    blink.next_t = blink.next_t or (now + 1.0 + math.random() * 2.0)
    local amt = 0
    if not blink.start and now >= blink.next_t then blink.start = now end
    if blink.start then
        local t = now - blink.start
        if t < BLINK_CLOSE then amt = t / BLINK_CLOSE
        elseif t < BLINK_CLOSE + BLINK_OPEN then amt = 1 - (t - BLINK_CLOSE) / BLINK_OPEN
        else blink.start, blink.next_t = nil, now + 2.0 + math.random() * 3.0 end
    end
    for _, e in ipairs(blink.list) do
        local o, c = e.open, e.closed
        local ok = pcall(e.j.call, e.j, "set_LocalPosition", Vector3f.new(o[1] + (c[1] - o[1]) * amt, o[2] + (c[2] - o[2]) * amt, o[3] + (c[3] - o[3]) * amt))
        if not ok then blink.list = nil return end      -- the body went (a load): looked up again when it is back
    end
end
re.on_pre_application_entry("PrepareRendering", coop8_guard("body details", function()
    if coop8_ghost_gen ~= GEN then return end
    -- not while loading: the friend's body goes with a load, and its eyelids' joints threw once as it went (bot A,
    -- 2026-11-30, "blink error: Invoke threw an exception" at a save's load and at a jump to the main menu, while
    -- "in play" still said yes for a moment): no posing while a scene transition runs either
    if coop8_in_play and not coop8_in_play() then return end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then return end
    coop8_each_friend(function()
        local ok, err = pcall(apply_bend)
        if not ok and not bend.err then bend.err = true log("aim bend error: " .. tostring(err)) end
        ok, err = pcall(apply_blink, os.clock())
        if not ok and not blink.err then blink.err = true log("blink error: " .. tostring(err)) end
    end)
    local ok, err = pcall(coat.apply)
    if not ok and not coat.err then coat.err = true log("coat error: " .. tostring(err)) end
    ok, err = pcall(apply_flare)
    if not ok and not flare.err then flare.err = true log("coat flare error: " .. tostring(err)) end
end))

-- Pose streaming (2026-11-27, ladders): while an event's motion jack drives our body (a ladder's PlayerLadder_Up /
-- _Down MotionJackFsm2: layer 0 Jacked), its clips come from the event's own bank, which the friend's body can't
-- play reliably (a borrowed bank resolved once, EndFrame 830, then never again: 0 in five tries). So the pose itself
-- goes over: the local rotations of the main joints (and the hip's local position), 15 times a second in the snapshot,
-- and the friend's game writes them onto our body just before drawing. Works for any jacked event action.
--   pose <hip x> <hip y> <hip z> <qx qy qz qw for each POSE_JOINTS joint>
local POSE_JOINTS = { "Hip", "Spine_0", "Spine_1", "Spine_2", "Neck_0", "Neck_1", "Head",
    "L_Shoulder", "L_UpperArm", "L_Forearm", "L_Hand", "R_Shoulder", "R_UpperArm", "R_Forearm", "R_Hand",
    "L_Thigh", "L_Shin", "L_Foot", "L_Toe", "R_Thigh", "R_Shin", "R_Foot", "R_Toe",
    -- fingers (2026-11-27): the grip on ladder rungs; 16 joints a hand
    "L_Palm", "L_Thumb1", "L_Thumb2", "L_Thumb3", "L_IndexF1", "L_IndexF2", "L_IndexF3", "L_MiddleF1",
    "L_MiddleF2", "L_MiddleF3", "L_RingF1", "L_RingF2", "L_RingF3", "L_PinkyF1", "L_PinkyF2", "L_PinkyF3",
    "R_Palm", "R_Thumb1", "R_Thumb2", "R_Thumb3", "R_IndexF1", "R_IndexF2", "R_IndexF3", "R_MiddleF1",
    "R_MiddleF2", "R_MiddleF3", "R_RingF1", "R_RingF2", "R_RingF3", "R_PinkyF1", "R_PinkyF2", "R_PinkyF3" }
-- The tail (2026-12-01): the pose goes on POSE_TAIL s after the jack ends, while our body blends back to its own clips
-- (it still turned 150-400 degrees a second for 0.5 s after Jacked went false, bots). Stopped with the jack, the
-- friend's game held the last pose and then jumped to its own clips, 70-77 degrees in one frame.
local POSE_TAIL = 0.6
-- Compact (2026-12-01): written out as text (four numbers a joint) the pose made each snapshot ~1670 bytes, over the
-- 1200 that Steam's legacy P2P sends unreliably, so CoopNet sent every snapshot of an event reliably - in order, and one
-- lost packet held back all the later ones until it was resent (review 2026-12-01; the friend's body froze, then
-- jumped). Now each joint's rotation is 7 characters: which of x y z w is largest (its sign made +), then the other
-- three in 12 bits each, 0..4094 over -1/sqrt(2)..1/sqrt(2) with 0 exactly at 2047 (0.06 degrees at most off, 20000
-- random rotations in a bot): ~420 bytes for the pose.
--   posec <hip x> <hip y> <hip z> <7 characters for each POSE_JOINTS joint>
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64C, B64V = {}, {}
for i = 1, 64 do B64C[i - 1] = B64:sub(i, i) B64V[B64:byte(i)] = i - 1 end
local QS = 0.70710678
local Q_NONE = "EAAAAAA"        -- no rotation (the joint missing there): 0 0 0 0, the joint left to the body's own clips
local function q_pack(x, y, z, w)
    local c = { x, y, z, w }
    local m, mv = 1, math.abs(x)
    for i = 2, 4 do local a = math.abs(c[i]) if a > mv then m, mv = i, a end end
    if mv < 1e-6 then return Q_NONE end
    local sg = c[m] < 0 and -1 or 1
    local out = B64C[m - 1]
    for i = 1, 4 do
        if i ~= m then
            local v = math.floor(c[i] * sg / QS * 2047 + 0.5) + 2047
            if v < 0 then v = 0 elseif v > 4094 then v = 4094 end
            out = out .. B64C[v // 64] .. B64C[v % 64]
        end
    end
    return out
end
-- the 7 characters at p of s -> x y z w (0 0 0 0: none)
local function q_unpack(s, p)
    local m = B64V[s:byte(p)]
    if m == nil or m > 3 then return 0, 0, 0, 0 end
    local c, k, sum = { 0, 0, 0, 0 }, 0, 0
    for i = 1, 4 do
        if i ~= m + 1 then
            local hi, lo = B64V[s:byte(p + 1 + 2 * k)] or 0, B64V[s:byte(p + 2 + 2 * k)] or 0
            k = k + 1
            local v = (hi * 64 + lo - 2047) / 2047 * QS
            c[i], sum = v, sum + v * v
        end
    end
    c[m + 1] = math.sqrt(math.max(0, 1 - sum))
    return c[1], c[2], c[3], c[4]
end
coop8_ghost_q_pack, coop8_ghost_q_unpack = q_pack, q_unpack     -- (for the bot tests)
local pose_src = { addr = nil, joints = nil, jack_t = nil, fp = nil, fp_t = -10 }
-- (owner 2026-12-21: "make sure third person animations are always played on the friends body even if they are playing
-- in first person") A first-person game turns its player's body and arms for its camera, 30-60 degrees at the hips and
-- hands and changing through a move, so its stream put that on the friend's copy of the body (the "known limit" of
-- 2026-12-01). The friend's game plays the move's own clip instead (the borrowed list, "wjack"), the one a third-person
-- game shows. That list can take a moment to load, or not be there at all: the body stood idle, gliding, meanwhile
-- (review 2026-12-21). So a first-person game still sends its pose, under another name ("posef", which a game before
-- v0.5.20 ignores), and it is put on only while the friend is in the move and its clip isn't playing here.
--   coop8_ghost_pose_send(jacked, in_tail, first_person, test)   -> "posec", "posef" or nil (first_person nil: not
--                                                                   known yet, as third person)
--   coop8_ghost_pose_take(kind, in_move, clip_on)                -> is this pose put on the body
function coop8_ghost_pose_send(jacked, in_tail, first_person, test)
    if test then return "posec" end
    if first_person == true then return jacked == true and "posef" or nil end
    return (jacked == true or in_tail == true) and "posec" or nil
end
function coop8_ghost_pose_take(kind, in_move, clip_on)
    if kind == "posef" then return in_move == true and clip_on ~= true end
    return kind == "posec"
end
-- The frame an outside clip starts on, `since` s after the friend's game named it (the body is drawn `delay` s behind
-- them; 60 frames a second); on its last frame when it would be over. Pure.
function coop8_ghost_ext_start(since, delay, endf)
    local f = ((since or 0) - (delay or 0)) * 60
    if f < 3 then return 0 end
    if endf and endf > 1 and f > endf - 1 then f = endf - 1 end
    return f
end
local function pose_first_person(now)
    if now - pose_src.fp_t >= 1.0 then
        pose_src.fp_t = now
        local td = sdk.find_type_definition("app.UtilApp")
        local m = td and td:get_method("isTPSGameMode")
        local ok, v = pcall(function() return m:call(nil) end)
        if ok and type(v) == "boolean" then pose_src.fp = (v == false) else pose_src.fp = nil end
    end
    return pose_src.fp
end
coop8_snapshot_providers = coop8_snapshot_providers or {}
coop8_snapshot_providers[#coop8_snapshot_providers + 1] = function(now)
    if coop8_ghost_gen ~= GEN then return nil end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and pm:get_field("<Player>k__BackingField")
    if not go then return nil end
    local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local L0 = mo and mo:call("getLayer", 0)
    local jacked = L0 and L0:call("get_Jacked") == true
    if jacked then pose_src.jack_t = now end
    local in_tail = pose_src.jack_t ~= nil and now - pose_src.jack_t < POSE_TAIL
    if not jacked and not in_tail and not coop8_pose_test then return nil end
    if coop8_pose_test == "off" then return nil end            -- (test switch: a third-person game without its stream)
    local kind = coop8_ghost_pose_send(jacked, in_tail, pose_first_person(now), coop8_pose_test and true or false)
    if not kind then return nil end
    local tr = go:call("get_Transform")
    if pose_src.addr ~= go:get_address() then
        pose_src.addr, pose_src.joints = go:get_address(), {}
        for i, n in ipairs(POSE_JOINTS) do pose_src.joints[i] = tr:call("getJointByName", n) end
    end
    local parts = {}
    local hip = pose_src.joints[1]
    local hp = hip and hip:call("get_LocalPosition")
    local hips = hp and string.format("%.3f %.3f %.3f", hp.x, hp.y, hp.z) or "0 0 0"
    for i = 1, #POSE_JOINTS do
        local j = pose_src.joints[i]
        local q = j and j:call("get_LocalRotation")
        parts[i] = q and q_pack(q.x, q.y, q.z, q.w) or Q_NONE
    end
    return { kind .. " " .. hips .. " " .. table.concat(parts) }
end
-- Blending (2026-12-01; owner: "the animations for the other person being grabbed appear jittery"): put on as they
-- came, the poses stepped 15 times a second. Each pose is kept with its snapshot's time on the friend's clock, and the
-- body is posed as it was DELAY s ago - the moment its place is drawn from (sample_at) - blended between the two poses
-- around that moment. coop8_enemies does the same for a held enemy's "ep" pose, on the same moment, so a grabbed body
-- and the lycan holding it stay together. The two helpers are pure:
--   coop8_pose_push(buf, t, v, max)  { t, v } kept newest last, at most max; an older time is dropped, one more than
--                                     1 s back (the friend's game restarted) starts the list over
--   coop8_pose_at(buf, rt, npos)     the values at rt: npos positions blended, then each quaternion the short way round,
--                                     normalised; the ends held; a joint sent as 0 0 0 0 (missing there) stays 0 0 0 0
function coop8_pose_push(buf, t, v, max)
    local last = buf[#buf]
    if last and t <= last.t then
        if t >= last.t - 1 then return end
        for i = #buf, 1, -1 do buf[i] = nil end
    end
    buf[#buf + 1] = { t = t, v = v }
    while #buf > (max or 6) do table.remove(buf, 1) end
end
-- va blended toward vb by k (over 1: on past vb, the same way), as coop8_pose_at blends
local function pose_mix(va, vb, k, npos)
    local out = {}
    for i = 1, npos do out[i] = va[i] + (vb[i] - va[i]) * k end
    for i = npos + 1, #va - 3, 4 do
        local ax, ay, az, aw = va[i], va[i + 1], va[i + 2], va[i + 3]
        local bx, by, bz, bw = vb[i], vb[i + 1], vb[i + 2], vb[i + 3]
        if (ax == 0 and ay == 0 and az == 0 and aw == 0) or (bx == 0 and by == 0 and bz == 0 and bw == 0) then
            out[i], out[i + 1], out[i + 2], out[i + 3] = bx, by, bz, bw
        else
            if ax * bx + ay * by + az * bz + aw * bw < 0 then bx, by, bz, bw = -bx, -by, -bz, -bw end
            local x, y, z, w = ax + (bx - ax) * k, ay + (by - ay) * k, az + (bz - az) * k, aw + (bw - aw) * k
            local m = math.sqrt(x * x + y * y + z * z + w * w)
            if m < 1e-6 then m = 1 end
            out[i], out[i + 1], out[i + 2], out[i + 3] = x / m, y / m, z / m, w / m
        end
    end
    return out
end
function coop8_pose_at(buf, rt, npos)
    local n = #buf
    if n == 0 then return nil end
    if n == 1 or rt <= buf[1].t then return buf[1].v end
    if rt >= buf[n].t then return buf[n].v end
    local a, b = buf[n - 1], buf[n]
    for i = n, 2, -1 do
        if buf[i - 1].t <= rt then a, b = buf[i - 1], buf[i] break end
    end
    return pose_mix(a.v, b.v, (rt - a.t) / (b.t - a.t), npos)
end
-- The friend's clock now, and the moment the friend's body is drawn at (nil until a sample of theirs came).
function coop8_ghost_friend_clock(now) if offset then return now - offset end return nil end
function coop8_ghost_render_time(now) if offset then return now - offset - DELAY end return nil end
coop8_ghost_pose_joints = POSE_JOINTS
local POSE_HOLD = 0.1          -- s past the newest pose that it is still put on (then the body's own clips again)
-- In and out over POSE_BLEND s (2026-12-01; owner: "only certain animations were choppy or jittery like when he goes
-- under the barbwire and when he opens the closet doors"): put on and taken off in one frame, the body jumped 70-88
-- degrees from its own clips to the stream and back (bots, t_jack_smooth.py). The weight goes up from the moment the
-- first pose is here - held until the drawn moment reaches it: the friend's events (their arms going off, the event's
-- clip starting) come with it, a little before the drawn body gets there - and down after the last pose. Each joint is
-- turned from where the body's own clips put it this frame toward the streamed one, by the weight; going out, toward
-- the last pose put on.
local POSE_BLEND = 0.2
-- Gaps (2026-12-01): poses that stop coming for a moment (packets lost: a Wi-Fi hiccup). Past the newest pose the body
-- goes on the way the last two went, slowing to a stop over POSE_HOLD s (held still, it froze for 0.1 s at every gap),
-- then blends toward its own clips (the event's clip plays there too). When poses come again, the pose put on goes from
-- where it was to the stream's over POSE_CATCH s: it jumped there (16 degrees in a frame, bots, snapshots held back
-- 0.3 s of every 1 s). The poses kept stay through a gap, so the stream picks up between the last one before it and the
-- first after (a new stream only after 1 s without one).
local POSE_CATCH = 0.15
-- (A first-person friend's pose in an event isn't the event's clip: their game turns the body and arms for its camera,
-- at the same clip frame 30-60 degrees off at the hips and hands, and the difference changes as the move goes - bots,
-- 2026-12-01. So in a long gap their body goes toward a pose up to that far off, then back. Tried: carrying the clip's
-- motion on with the offset at the gap's start drifted further, up to 72 degrees in 0.3 s; holding still is worse
-- still - in the shelf push the arms turn ~150 degrees a second.)
local pose_in = { buf = {}, t = -100, vals = nil, joints = nil, root = nil, w = 0.0, wt = nil, last = nil, live = false,
    gap = false, catch = nil }
-- (audit 2026-12-18) a number from the friend's text, finite and on a map (|x| < 1e6), else nil ("1e999" is inf to
-- tonumber, and a NaN never equals itself). A global: this chunk is at Lua's 200-local limit.
function coop8_ghost_fin(x)
    x = tonumber(x)
    if x == nil or x ~= x or x >= 1e6 or x <= -1e6 then return nil end
    return x
end
coop8_snapshot_handlers = coop8_snapshot_handlers or {}
function coop8_ghost_pose_handler(lines, t, now)
    if coop8_ghost_gen ~= GEN then return end
    for _, l in ipairs(lines) do
        local v = nil
        local kind = l:match("^(pose[cf]) ")
        if kind and coop8_ghost_pose_take(kind, G.fmove ~= nil and G.fmove.on == true, G.ext_playing ~= nil) then
            local hx, hy, hz, q = l:match("^pose[cf] (%S+) (%S+) (%S+) (%S+)$")
            hx, hy, hz = coop8_ghost_fin(hx), coop8_ghost_fin(hy), coop8_ghost_fin(hz)
            if q and #q == 7 * #POSE_JOINTS and hx and hy and hz then
                v = { hx, hy, hz }
                for i = 1, #POSE_JOINTS do
                    local x, y, z, w = q_unpack(q, 1 + (i - 1) * 7)
                    v[#v + 1], v[#v + 2], v[#v + 3], v[#v + 4] = x, y, z, w
                end
            end
        elseif l:sub(1, 5) == "pose " then             -- (a game before v0.5.6: four numbers a joint)
            v = {}
            for w in l:sub(6):gmatch("%S+") do v[#v + 1] = tonumber(w) end
        end
        if v then
            if #v == 3 + 4 * #POSE_JOINTS then
                local tt, b = t or now, pose_in.buf
                -- a pose long after the last one kept (a body hidden meanwhile): a new stream, not blended from that
                if b[#b] and tt > b[#b].t + 1.0 then pose_in.buf = {} end
                -- (20 kept, 1.3 s at the friend's 15 a second: the drawn moment is DELAY behind the newest, and up to
                -- 0.8 s more after a stall here the game makes up - coop8_draw_clock_step; 6 held it still there)
                coop8_pose_push(pose_in.buf, tt, v, 20)
                pose_in.vals, pose_in.t = v, now
            end
            return
        end
    end
end
coop8_snapshot_handlers[#coop8_snapshot_handlers + 1] = coop8_ghost_pose_handler
-- The streamed pose drives the whole body this frame (the aim bend and the head's look keep off it then); while it
-- blends in or out they still act on the body's own pose, which the stream is blended with.
function coop8_ghost_pose_active() return pose_in.w >= 1.0 end
-- q (the body's own rotation) turned toward x y z w by k (0..1), the short way round, normalised (nil if degenerate)
local function toward(q, x, y, z, w, k)
    local ax, ay, az, aw = q.x, q.y, q.z, q.w
    if ax * x + ay * y + az * z + aw * w < 0 then x, y, z, w = -x, -y, -z, -w end
    x, y, z, w = ax + (x - ax) * k, ay + (y - ay) * k, az + (z - az) * k, aw + (w - aw) * k
    local m = math.sqrt(x * x + y * y + z * z + w * w)
    if m < 1e-6 then return nil end
    return x / m, y / m, z / m, w / m
end
-- By the draw clock, as the body is placed (v0.5.8): by os.clock() here - read just before the drawing, at a moment of
-- the frame that wanders, in 1 ms steps - the pose stepped 0.85-1.15 of the frame's time; by the frame clock it went on
-- by a stall in one frame, then at half the world's speed (t_pose_even). The poses' arrivals go by the frame clock.
local function apply_pose()
    local now, fnow = coop8_draw_clock(), coop8_frame_clock()
    local dt = math.max(0, math.min(0.1, now - (pose_in.wt or now)))
    pose_in.wt = now
    if coop8_ghost_gen ~= GEN then pose_in.w = 0.0 return end
    -- live: a pose is here and the drawn moment isn't past the newest one (+ POSE_HOLD); before the first one, that
    -- first one is held (coop8_pose_at)
    local b, rt = pose_in.buf, coop8_ghost_render_time(now)
    local live = #b > 0 and fnow - pose_in.t <= 1.0
    if live then
        if rt then live = rt <= b[#b].t + POSE_HOLD else live = fnow - pose_in.t < 0.4 end
    end
    if not live and #b > 0 and fnow - pose_in.t > 1.0 then pose_in.buf = {} end
    -- not drawn (no body yet, or hidden): nothing seen to blend from - it shows already posed, or not (review
    -- 2026-12-01: a body shown during the friend's interaction morphed into it over 0.2 s)
    if G.state ~= "ready" or not G.shown or not G.rtr then
        pose_in.w, pose_in.last, pose_in.catch, pose_in.live, pose_in.gap = live and 1.0 or 0.0, nil, nil, false, false
        return
    end
    local gap = live and rt ~= nil and rt > b[#b].t
    -- the stream back (after a gap, or after the body blended toward its own clips) while the pose put on before still
    -- shows: from that pose to the stream's (see POSE_CATCH)
    if live and not gap and (not pose_in.live or pose_in.gap) and pose_in.last and pose_in.w > 0 then
        pose_in.catch = { from = pose_in.last, t0 = now }
    end
    pose_in.live, pose_in.gap = live, gap
    if live then pose_in.w = math.min(1.0, pose_in.w + dt / POSE_BLEND)
    else pose_in.w = math.max(0.0, pose_in.w - dt / POSE_BLEND) end
    if pose_in.w <= 0 then pose_in.last, pose_in.catch = nil, nil return end
    if pose_in.root ~= G.root then
        pose_in.root, pose_in.joints = G.root, {}
        for i, n in ipairs(POSE_JOINTS) do pose_in.joints[i] = G.rtr:call("getJointByName", n) end
    end
    local v = pose_in.last
    if live then
        local n = #b
        if gap and n >= 2 and b[n].t - b[n - 1].t > 0.01 and b[n].t - b[n - 1].t < 0.5 then
            -- on past the newest pose, slowing to a stop at POSE_HOLD: e - e^2 / 2H of the last two's speed
            local e = math.min(rt - b[n].t, POSE_HOLD)
            v = pose_mix(b[n - 1].v, b[n].v, 1 + (e - e * e / (2 * POSE_HOLD)) / (b[n].t - b[n - 1].t), 3)
        else
            v = (rt and coop8_pose_at(b, rt, 3)) or pose_in.vals
        end
        local c = pose_in.catch
        if c and v then
            local k = (now - c.t0) / POSE_CATCH
            if k >= 1 then pose_in.catch = nil
            else v = pose_mix(c.from, v, k, 3) end
        end
        pose_in.last = v
    end
    if not v then return end
    local k = pose_in.w
    local hip = pose_in.joints[1]
    if hip then
        local x, y, z = v[1], v[2], v[3]
        if k < 1 then
            local p = hip:call("get_LocalPosition")
            if p then x, y, z = p.x + (x - p.x) * k, p.y + (y - p.y) * k, p.z + (z - p.z) * k end
        end
        hip:call("set_LocalPosition", Vector3f.new(x, y, z))
    end
    for i = 1, #POSE_JOINTS do
        local j, o = pose_in.joints[i], 3 + (i - 1) * 4
        local x, y, z, w = v[o + 1], v[o + 2], v[o + 3], v[o + 4]
        if j and not (x == 0 and y == 0 and z == 0 and w == 0) then
            if k < 1 then
                local q = j:call("get_LocalRotation")
                local bx, by, bz, bw
                if q then bx, by, bz, bw = toward(q, x, y, z, w, k) end
                if bx then x, y, z, w = bx, by, bz, bw end
            end
            j:call("set_LocalRotation", Quaternion.new(w, x, y, z))
        end
    end
end
re.on_pre_application_entry("PrepareRendering", coop8_guard("body pose", function()
    if coop8_ghost_gen ~= GEN then return end
    -- not while loading: the body goes with a load, and posing it then threw (via.Joint.set_LocalPosition, bot B at a
    -- reload, 2026-12-01), as its eyelids' joints did for the blink (see the bend's callback above). The weight's clock
    -- goes on meanwhile (review 2026-12-01: the first frame after took a 0.1 s step, half the blend in one frame).
    if coop8_in_play and not coop8_in_play() then coop8_each_friend(function() pose_in.wt = coop8_draw_clock() end) return end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then coop8_each_friend(function() pose_in.wt = coop8_draw_clock() end) return end
    coop8_each_friend(function()
        local ok, err = pcall(apply_pose)
        if not ok and not pose_in.err then pose_in.err = true log("pose error: " .. tostring(err)) end
    end)
end))
coop8_snapshot_any[coop8_ghost_pose_handler] = true      -- (a pose is put on the body of whoever sent it)
-- Friend k's things of the body details above (coop8_use; the rest: coop8_slot_swaps.ghost)
coop8_slot_data.ghost_body = {}
coop8_slot_swaps.ghost_body = function(from, to)
    local all = coop8_slot_data.ghost_body
    all[from] = { bend, look, flare.g, coat.g, blink, pose_in }
    local s = all[to] or { { pitch = 0, err = false, retry_t = 0 }, { yaw = 0, pitch = 0 }, {}, {}, { err = false },
        { buf = {}, t = -100, w = 0.0, live = false, gap = false } }
    bend, look, flare.g, coat.g, blink, pose_in = s[1], s[2], s[3], s[4], s[5], s[6]
end
