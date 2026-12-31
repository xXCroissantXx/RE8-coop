-- coop8_gimmicks.lua: village-coop, shared level props ("story gimmicks": a curtain that gets pulled, a trap that
-- drops, a roller that starts, a note that has been read...).
-- RE8 facts (NOTES.md, 2026-11-27): the story sets and checks the state of level props through app.FsmStateSet /
-- app.FsmStateCheck. Each has a list of app.FsmStateManager.FsmStateData (component app.RegisterFsmStateSet /
-- app.RegisterFsmStateCheck, field "parameter"): Target = the prop's GameObject, BT = its behaviour tree, whose
-- current node is the prop's state ("Before" / "Down", "Init" / "Roll" / "End", "TextOff" / "TextOn"...).
-- Many of those are set by a trigger zone that only the player who walked there fires, so the friend's game never
-- got them: in Luiza's house the curtain wasn't pulled and props were missing in the friend's cutscene (owner,
-- 2026-11-27).
-- Shared here: the state of every prop the story sets or checks, for props only (objects named sm<digits>_...,
-- the game's set models). The story's own helper trees are left alone: moving those is moving the story, which
-- coop8_story.lua does the safe way.
-- Event (coop8_ghost.lua's reliable channel):
--   fsm <id> <state>          id = "<object name>@<x>,<y>,<z>" (props don't move)
-- SAFETY RULE as everywhere: the prop list is read from the scene again on every look; nothing cached is touched.

local GEN = (coop8_gimmicks_gen or 0) + 1
coop8_gimmicks_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_gimmicks] " .. tostring(msg)) end end

local POLL_EVERY = 0.5      -- s between looks
local APPLY_GUARD = 3.0     -- s: a state we set on the friend's word isn't sent back

coop8_gimmicks = { known = {}, pending = {}, pending_sync = {}, applying = {}, sent = 0, applied = 0, props = 0 }
local G = coop8_gimmicks

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end

-- Interactable props (2026-11-27): a drawer the bot opened stayed shut in the owner's game - its state isn't set by
-- the story, so the list above never had it (sm82_028_Wooddrawer_00_Open: "Open_Pause" in one game, "Default_Close"
-- in the other). Every set model (sm<digits>_...) that has an interaction under it (InteractNormal: drawers,
-- cabinets, boxes, toilets, wells...) is shared too. Found by walking up from each interaction to the first set
-- model with a behaviour tree; remembered by id (the interaction object goes away once a drawer is open), and the
-- object is looked up again by name and position on every read.
G.inter = G.inter or {}            -- id -> true (props with an interaction)
G.flips = G.flips or {}
G.muted = G.muted or {}
-- Saved props (2026-11-27): the game marks the props whose state belongs to the save with app.PropsBehaviorTreeSave
-- (46 in the house area of the bot's game; 200 set models have a tree, ~100 of them weren't shared). Those are world
-- state by the game's own word, so all of them are shared. Cutscene actors (names with c<nn>e<nnn>) are left out:
-- their trees run only while their scene plays.
G.saved = G.saved or {}
-- Scripted doors (2026-12-21, owner: "the first door you open in the village seems to be really scrippted and isn't
-- fully sync'd"; bots: the opener's door stood open, the friend's shut). The first house's door
-- (sm81_051_WoodDoor_00_Door_EventOpen4) is two objects: the door itself (app.DoorBehavior, its logic tree, a mesh
-- that draws only once that tree is at End) and, straight under it, its drawn leaf (sm81_051_WoodDoor_00: its own
-- mesh, a motion tree, the interact event). The slow push plays on the leaf (its motion tree: ..._Open_Slow_R_PS ->
-- ..._Open_Slow_R, 280 frames), then the logic goes to End, which draws the door for the leaf, and the door is an
-- ordinary one from there (open at -98.6, shutting by itself like any other). The friend's game got neither: the
-- leaf has no interaction or save marker of its own, and the logic was held back as a passage's (its event carries
-- our player 2.9 m, through the doorway). So:
--   * such a leaf is a shared prop (G.leaf): its motion state goes out as any prop's, and the friend's leaf opens
--     while our player pushes;
--   * a door's logic is sent at End however far its event carried our player (coop8_gimmicks_logic_decide's door).
-- The game's own event can't be run for the door alone: started without our player's part
-- (GameEventActionController.startTask skipped for it) it waits for good, our player's event controller left busy;
-- started whole, it takes our player through the doorway (bot B, three tries).
--   coop8_gimmicks_door_leaf(name, has_event, parent_is_door)   a set model with an interact event, under a door
G.leaf = G.leaf or {}              -- id -> true (the drawn leaves of scripted doors)
function coop8_gimmicks_door_leaf(name, has_event, parent_is_door)
    if type(name) ~= "string" or not name:match("^sm%d+_") or name:match("c%d+e%d+") then return false end
    return has_event == true and parent_is_door == true
end
-- Each component is looked at once (2026-11-30, owner: "make the game more optimized"; profile: these walks and
-- read_props' cost up to 40 ms at a time, a hitch twice a second). A component in the list read now at an address
-- seen before is the same one; a gone one's address drops out as the lists are read fresh. Every 30 s all are looked
-- at again, in case the game put a new one where an old one was. Nothing is kept while a load runs (half-built props).
-- The kinds take turns, one a look (a search of the whole scene costs up to 1 ms each): each is looked at every 4 s.
local INTER_KINDS = { "app.PropsBreakItemBoxParam", "app.PropsBehaviorTreeSave", "app.InteractNormal", "app.InteractHold",
    "app.InteractEventAction" }
local inter_t, inter_i, inter_seen, inter_seen_t = -100, 0, {}, {}
G.crates = G.crates or {}
local function steady_now()           -- in play (the looks keep what they named only then)
    return not coop8_in_play or coop8_in_play()
end
-- settled (coop8_story.lua: in play 6 s, no chapter change for 10 s): the friend's states are applied only then
-- (review 2026-11-30: settled for the caches too re-named every tree for the first 6 s after each load)
-- the load is over: LOAD_OVER s in play (coop8_story.lua). Until then what changes here is the save going back in.
local LOAD_OVER = 2.0
local function load_over(now) return coop8_play_for == nil or coop8_play_for(now) >= LOAD_OVER end
local function settled_now()
    return steady_now() and (not coop8_settled or coop8_settled(os.clock()) == true)
end
-- a component's object: one call (a method looked up once), for the identity checks below
local GET_GO = sdk.find_type_definition("via.Component"):get_method("get_GameObject")
local function owner_addr(c)
    local ok, go = pcall(GET_GO.call, GET_GO, c)
    return ok and go and go:get_address() or nil, ok and go or nil
end
local function find_interactables(now)
    if now - inter_t < 0.75 then return false end
    inter_t = now
    inter_i = inter_i % #INTER_KINDS + 1
    local kind = INTER_KINDS[inter_i]
    local keep = steady_now()
    local fresh = not keep or now - (inter_seen_t[kind] or -100) > 30
    if fresh then inter_seen_t[kind] = now end
    local was, seen = inter_seen[kind] or {}, {}
    local function look(c, f)              -- f once per component; again next time if it failed (half-built)
        local ga = owner_addr(c)
        if not ga then return end
        local a = c:get_address() .. ":" .. ga      -- (the component and its object: review 2026-11-30, reused addresses)
        if was[a] and not fresh then seen[a] = true return end
        if pcall(f) then seen[a] = true end
    end
    local list = find_all(kind) or {}
    if kind == "app.PropsBreakItemBoxParam" then
        -- Breakable item boxes (crates) are left out of the state sharing here: they have their own below ("crate"),
        -- which breaks them the way the game does.
        for _, c in ipairs(list) do
            look(c, function()
                local go = c:call("get_GameObject")
                local p = go:call("get_Transform"):call("get_Position")
                G.crates[string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), p.x, p.y, p.z)] = true
            end)
        end
    elseif kind == "app.PropsBehaviorTreeSave" then
        for _, c in ipairs(list) do
            look(c, function()
                local go = c:call("get_GameObject")
                local name = go:call("get_Name")
                if not name:match("^sm%d+_") or name:match("c%d+e%d+") then return end
                if not go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")) then return end
                local p = go:call("get_Transform"):call("get_Position")
                G.saved[string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)] = true
            end)
        end
    elseif kind == "app.InteractEventAction" then
        -- the drawn leaf of a scripted door (G.leaf, above): the event's own object, straight under the door
        for _, c in ipairs(list) do
            look(c, function()
                local go = c:call("get_GameObject")
                local tr = go:call("get_Transform")
                local par = tr:call("get_Parent")
                local pgo = par and par:call("get_GameObject")
                local door = pgo ~= nil and pgo:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior")) ~= nil
                local name = go:call("get_Name")
                if not coop8_gimmicks_door_leaf(name, true, door) then return end
                if not go:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2")) then return end
                local p = tr:call("get_Position")
                G.leaf[string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)] = true
            end)
        end
    else
        for _, c in ipairs(list) do
            look(c, function()
                local tr = c:call("get_GameObject"):call("get_Transform")
                for _ = 1, 4 do
                    tr = tr and tr:call("get_Parent")
                    local go = tr and tr:call("get_GameObject")
                    local name = go and go:call("get_Name")
                    if name and name:match("^sm%d+_") then
                        local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                        if bt then
                            local p = tr:call("get_Position")
                            G.inter[string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)] = true
                        end
                        break
                    end
                end
            end)
        end
    end
    inter_seen[kind] = keep and seen or {}
end

-- Props with two trees (2026-12-02; playtest 2026-11-30: the owner opened a closet, sm82_010_Closet_04_PLOpen, and it
-- showed open for the friend, who still had to open it again). Closets, drawers, the faucet... carry two trees on one
-- object: the motion tree (via.motion.MotionFsm2, the animation: sm82_010_Event_Open_Closet_PS -> _F1 -> _F1_PE) and
-- the logic tree (via.behaviortree.BehaviorTree, whose node offers the interaction: InteractCheck -> Event -> End; a
-- drawer's InteractCheck -> Event -> InteractCheck_Opened). Only one was shared: the first tree read with a node - the
-- motion tree mostly, the logic tree for a moment after a load before the motion tree had one, so the state flipped
-- between the two, went out as a change and was "no state ... here" in the other game (logs 2026-11-30, 12-02). The
-- friend's motion state played the animation here and the logic stayed at InteractCheck: the prompt stayed. Bots
-- (2026-12-02, the drawer, the faucet): the opener's End / InteractCheck_Opened set on the other's logic tree took its
-- motion to the end pose (the node's own action), switched the open interaction off (and a drawer's close one on) and
-- played nothing on that game's player.
-- So a prop with both trees is shared as two: its id = its motion tree only; "<id>#L" = its logic tree, when that
-- offers an interaction (an InteractCheck node). An event state is never shared that way: set here, the friend's
-- event plays on this game's player (owner's log 2026-11-30: the friend's album "Event", and 0.4 s later the owner's
-- player was jacked by the album's controller). The logic goes out only
--   * after our own player's interaction with that prop: our press (the game's OnSuccessInteract on the prop's
--     InteractNormal, for our player), or our player jacked by the controller under it (the set model above that
--     controller: one standing beside it isn't it);
--   * once our player is free and the prop at rest (End, InteractCheck_<...>) - after a press, at a rest state other
--     than the one pressed (a drawer open, InteractCheck_Opened, shut again: its Close node plays nothing on our
--     player, so only the press tells it was ours; bots 2026-12-02, the friend's drawer stayed open);
--   * when the prop's event carried our player PASSAGE_M or less (one that carries you through - a closet's back, a
--     fence - is a passage, each player's own: shut in the friend's game, they'd be left on the wrong side);
-- and the friend's is taken only onto a copy untouched (InteractCheck) or at rest here, never while ours is mid-way.
-- An older game keeps "<id>#L" waiting for a prop it never finds (harmless).
--   coop8_gimmicks_logic_rest(state)                 End / InteractCheck_<...>
--   coop8_gimmicks_logic_decide(act, state, jacked, x, y, z, now, door)   the sender: "no" (not ours) / "wait" /
--       "send" / "passage" (never a door's: door = true) / "drop" (never came to rest); act = { t, x, y, z, from }: x, y, z where the prop's event first had
--       our player (none: no event had it), from the prop's state at our press (none: seen by the jack alone)
--   coop8_gimmicks_logic_track(act, jacked, x, y, z)  one look at our player during it (where the event had it)
--   coop8_gimmicks_jack_prop(game object)            "<id>#L" of the set model it is under (our jack's controller)
--   coop8_gimmicks_logic_accept(ours, friend's)      the receiver: "apply" / "same" / "refuse" (not at rest) / "busy"
local PASSAGE_M = 1.5           -- m: carried farther by the prop's event = a passage (the faucet: 0.14, bot A)
local LOGIC_ACT_FOR = 60        -- s: our interaction with a prop is forgotten if the prop never comes to rest
G.twin = G.twin or {}           -- id -> true: a prop with both trees (the id is its motion tree's only)
G.sh_press = G.sh_press or {}      -- a shelf's id -> when our player last used it
G.lact = G.lact or {}           -- "<id>#L" -> { t, x, y, z, from }: our player's interaction with it (see decide)
G.lsent = G.lsent or {}         -- "<id>#L" -> the rest state we sent (for the re-sync)
function coop8_gimmicks_logic_rest(st)
    st = st ~= nil and tostring(st) or ""
    return st == "End" or st:find("^InteractCheck_.") ~= nil
end
function coop8_gimmicks_logic_decide(act, st, jacked, x, y, z, now, door)
    if not act then return "no" end
    if now - act.t > LOGIC_ACT_FOR then return "drop" end
    if jacked or not coop8_gimmicks_logic_rest(st) then return "wait" end
    if act.from ~= nil and st == act.from then return "wait" end      -- pressed: the prop hasn't left that state yet
    -- (where the event let our player go, when looks saw it: not where our player has walked since)
    local ex, ey, ez = act.ex or x, act.ey or y, act.ez or z
    -- (a door stays open behind our player: no passage, see G.leaf)
    if not door and act.x and math.sqrt((ex - act.x) ^ 2 + (ey - act.y) ^ 2 + (ez - act.z) ^ 2) > PASSAGE_M then return "passage" end
    return "send"
end
-- one look at our player during our interaction: while the prop's event has it, where it first (x, y, z) and last
-- (ex, ey, ez) was (review 2026-12-02: measured at the look after the event let go, running on looked a passage)
function coop8_gimmicks_logic_track(act, jacked, x, y, z)
    if not (act and jacked) then return end
    if not act.x then act.x, act.y, act.z = x, y, z end
    act.ex, act.ey, act.ez = x, y, z
end
function coop8_gimmicks_logic_accept(mine, friend)
    if not coop8_gimmicks_logic_rest(friend) then return "refuse" end
    if mine ~= "InteractCheck" and not coop8_gimmicks_logic_rest(mine) then return "busy" end
    if mine == friend then return "same" end
    return "apply"
end
-- What a tree is to its set model: "motion" (not a plain logic tree: the prop's id, as before), "solo" (a logic tree
-- with no motion tree beside it: the prop's id, as before), "twin_ic" (beside a motion tree, offering an interaction:
-- "<id>#L"), "twin" (beside a motion tree, no InteractCheck: not shared - a passage's End2, a shelf's...), "twin_wait"
-- (beside a motion tree, not loaded yet: looked at again).
-- The key a tree is shared under (playtest 2026-12-19, the lantern puzzle's hidden wall sm80_326_HideWall_00_Open: its
-- animation was shared and opened on the friend's screen, its logic - driven by the puzzle, offering no interaction,
-- the part whose "Open" takes the wall's collision away - wasn't, and the friend walked into an open-looking wall):
-- "motion" / "solo": the prop's id; "twin_ic": "<id>#L"; "twin" (logic with no interaction) on a prop nobody presses
-- (no InteractNormal / InteractHold under it, G.inter): "<id>#P", shared like a motion tree. A pressed one's ("twin":
-- a passage's End2, a shelf's...) stays each player's own.
function coop8_gimmicks_tree_key(id, kind, pressed)
    if kind == "motion" or kind == "solo" then return id end
    if kind == "twin_ic" then return id .. "#L" end
    if kind == "twin" and not pressed then return id .. "#P" end
    return nil
end
-- The masks on the altar in Rose's castle (sm90_116/117/118_Mask*_00, each its own item slot with a zoom) are shared as the altar's
-- state by coop8_rose.lua, not as props (bots 2026-12-23: the friend's camera went to the altar and their bag opened at each press,
-- and after two tries the slot counted as changing by itself: the placed mask never came over).
-- The machine that cuts the handcuffs at the end of the chase (sm80_365_RollerTrap_00_Game) starts by itself as its player comes near and
-- goes on into the cutting, which takes that player: each game's own (bots 2026-12-24: the friend's Roll started ours while we were still
-- far back in the tunnels, the cutting played on us there, and the machine was used up with our cuffs still on).
-- Nor the shutter that closes behind a player at the top of Lady Dimitrescu's tower (sm80_417_BossShutter_00_OpenClose): the first one in
-- would shut the friend out.
-- Nor the floor shown in the factory lift's car (sm80_228_Ev_02_Set), nor the light over a lift's door (sm80_348_Indicator): the car is each
-- game's own (coop8_lift.lua).
function coop8_gimmicks_shared_name(name)
    name = tostring(name)
    return name:find("^sm%d+_") ~= nil and not name:find("^sm90_11[678]_Mask") and not name:find("^sm80_365_RollerTrap")
        and not name:find("^sm80_417_BossShutter") and not name:find("^sm80_228_Ev_") and not name:find("^sm80_348_Indicator")
end
-- A state's name as this game has it: a space in it goes over as "_" (Moreau's windmill: "sm80_262_Gimmick_Turn_Windmill _Loop" was "no state ...
-- here" in the other game, bots 2026-12-24). has(name): is it one here. nil: not here. Pure.
function coop8_gimmicks_state_here(state, has)
    if has(state) then return state end
    local at = {}
    for i = 1, #state do if state:sub(i, i) == "_" then at[#at + 1] = i end end
    for _, i in ipairs(at) do
        local s = state:sub(1, i - 1) .. " " .. state:sub(i + 1)
        if has(s) then return s end
    end
    local all = state:gsub("_", " ")
    return has(all) and all or nil
end
-- A state that is only its own player's: the camera taken to the prop, the bag open to choose an item. Never sent, never taken.
function coop8_gimmicks_state_own(state)
    state = tostring(state)
    return state == "CameraZoom" or state == "ItemUseCheck"
end
local function tree_kind(bt, go)
    local tn = safe(function() return bt:get_type_definition():get_full_name() end)
    if tn ~= "via.behaviortree.BehaviorTree" then return "motion" end
    if not safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2")) then return "solo" end
    if (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return "twin_wait" end
    return safe(bt.call, bt, "hasNode(System.String)", "InteractCheck") == true and "twin_ic" or "twin"
end

-- A prop whose own tree takes an item (the four flasks' pedestal, sm80_211_4NoblePedestal_01_ItemUse; 2026-12-23, bots): every step
-- of a use was shared, so the friend's bag opened with ours at the first flask, and one player placing flask after flask counted as a
-- prop changing by itself: muted, the rest never came over, and the flasks were gone from both bags. Of such a tree only what a use
-- did is shared (a flask shown and counted, the end), never the prompt, the bag or a message: a prompt put away goes on to the bag.
-- And nothing of a tree that takes the player into a scene (the windmill's crank door: its Success goes on to it by itself, and the
-- friend was pulled to the door from where they stood): where it ends is told by the slot itself (slotend).
--   coop8_gimmicks_slot_carry(actions, scene)     the node's action types (without "app."), a tree with such a scene: is it shared
-- (Its End still goes over as a state too, for friends before 2026-12-23, and from them and the world check: taken as a slotend.)
local SCENES = { InteractEventSet = true, InteractStart = true }
local SLOT_OVER = { End = true, EndState = true, SpawnedItem = true, Allend = true }
function coop8_gimmicks_slot_carry(actions, scene)
    if scene then return false end
    local does = false
    for _, a in ipairs(actions) do
        if a:find("^ItemUseCheck") or a == "InteractCheck" or SCENES[a] then return false end
        if a == "FsmStateSet" or a == "PropsProgressAdd" or a == "PropsProgressSet" or a == "PropsStateSet" or a == "PropsSaveStateMarkerAction" then does = true end
    end
    return does
end
local slot_trees = {}              -- object name -> { shared = { [node] = true }, scene }, or false: its tree takes no item
local function slot_state_own(id, p)      -- -> not shared, its tree takes an item, the end of one with a scene
    if p.lic or not p.bt then return false end
    local name = id:match("^([^@]+)")
    local t = slot_trees[name]
    if t == nil then
        if safe(function() return p.bt:get_type_definition():get_full_name() end) ~= "via.behaviortree.BehaviorTree" then return false end
        local out, takes, scene = {}, false, false
        local ok = pcall(function()
            for _, nd in ipairs(p.bt:get_tree(0):get_tree_object():get_nodes()) do
                local acts = {}
                for _, a in ipairs(nd:get_actions() or {}) do acts[#acts + 1] = (a:get_type_definition():get_full_name():gsub("^app%.", "")) end
                for _, a in ipairs(acts) do takes, scene = takes or a:find("^ItemUseCheck") ~= nil, scene or SCENES[a] == true end
                out[tostring(nd:get_name())] = acts
            end
            for n, acts in pairs(out) do out[n] = coop8_gimmicks_slot_carry(acts, scene) or nil end
        end)
        if not ok then return false end
        t = takes and { shared = out, scene = scene } or false
        slot_trees[name] = t
    end
    if t == false then return false, false, false end
    local over = t.scene and SLOT_OVER[tostring(p.state)] == true
    return not over and t.shared[tostring(p.state)] ~= true, true, over
end

-- Every prop the story sets or checks right now: id -> { bt, state }. nil when the scene can't be read. Read in two
-- parts (the trees, then the registers: read_trees / read_regs), which poll takes on two frames.
-- The trees' ids by address (2026-11-30, profile: naming every tree each look cost 7-9 ms, 1,173 trees in the village,
-- 204 of them set models): a tree is named once (id, or false for one that isn't a set model), the same address in
-- the list read later is the same tree, and only the props asked about are read. As find_interactables: gone
-- addresses drop out, all are named again every 30 s, and nothing is kept while a load runs.
local bt_ids, bt_ids_t = {}, -100
local reg_ids, reg_params, reg_t = {}, {}, -100
-- (2026-12-22, profile: the look was still 6-12 ms in one frame. About 970 of the village's 1,173 trees are no props of ours,
-- and asking each for its object, to be sure it is still the one named, was most of it: these take turns, an eighth a look.
-- A prop's own tree is still asked every look.)
local bt_turn = 0
-- (2026-12-23, profile: naming all of them again every 30 s was one 14 ms frame. A sixtieth of them, by address, is named again at
-- each look, twice a second: each one still within 30 s.) Pure: is it address a's turn at look n
function coop8_gimmicks_renew(a, n) return (a >> 4) % 60 == n % 60 end
local bt_look, reg_look = 0, 0
-- Two props under one name at one place, one switched off (a double gate's two bars, sm80_092_Obex_00_Set: one hangs on the closed gate, the
-- other is off): the first found was read, and when that was the one switched off, the bar one player took away stayed across the gate in
-- the friend's game (bots 2026-12-30). The one that is on is the one players see: it takes the place of one that is off. Pure:
--   had, had_on: the object read so far and whether it is on; new, new_on: another tree's
function coop8_gimmicks_twin_takes(had, had_on, new, new_on)
    return had ~= new and had_on == false and new_on == true
end
-- The state an id was in at the last look, or nil when another object is read under it now (the bar that is on swings away with its door, so
-- the one switched off is left at the old place; or the story switched the twins over): that is no change of the prop, and never sent.
function coop8_gimmicks_known_state(was, was_ga, ga)
    if was_ga and ga and was_ga ~= ga then return nil end
    return was
end
G.known_ga = G.known_ga or {}      -- id -> the object's address it was read from
local function is_on(go) return safe(go.call, go, "get_Update") end
function coop8_gimmicks_read_afresh() bt_ids_t, reg_t = -100, -100 end        -- (tests)
local function read_trees()
    local out, n = {}, 0
    -- the interactable and saved ones first (any set model with a tree whose id is in G.inter or G.saved)
    if next(G.inter) or next(G.saved) or next(G.leaf) then
        local now, keep = os.clock(), steady_now()
        if not keep or bt_ids_t < 0 then bt_ids, bt_ids_t = {}, now end
        bt_look = bt_look + 1
        local seen = {}
        bt_turn = (bt_turn + 1) % 8
        for i, bt in ipairs(find_all("via.behaviortree.BehaviorTree") or {}) do
            local a = bt:get_address()
            local e, id = bt_ids[a], nil
            if e and coop8_gimmicks_renew(a, bt_look) then e = nil end
            if e and e.id == false and i % 8 ~= bt_turn then seen[a] = e goto next_tree end
            local ga, go = owner_addr(bt)
            local same = e and e.go == ga
            if same then id = e.id                             -- the same tree on the same object (review 2026-11-30)
            elseif ga then
                local ok, v = pcall(function()
                    local name = go:call("get_Name")
                    if not coop8_gimmicks_shared_name(name) then return false end
                    -- a crate is shared its own way ("crate", below), never as a prop's state: known by its component,
                    -- not by whichever look saw it first (review 2026-11-30: a crate seen first as an interactable went
                    -- out as "fsm ... Broken", and the friend's copy was left whole, empty and unbreakable)
                    if go:call("getComponent(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")) then return false end
                    local p = go:call("get_Transform"):call("get_Position")
                    return string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)
                end)
                if ok then id = v end                      -- (false: no prop of ours; a failed look is tried again)
            end
            -- (the tree's kind, see tree_kind: once per tree, like its id; "twin_wait" again next look)
            local kind = same and e.kind or nil
            if id and not kind then kind = tree_kind(bt, go) end
            -- (a door: once per tree, like its kind; for its logic, see coop8_gimmicks_logic_decide)
            local door = nil
            if same then door = e.door end
            if id and door == nil then door = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.DoorBehavior")) ~= nil end
            if id ~= nil then seen[a] = { id = id, go = ga, kind = kind ~= "twin_wait" and kind or nil, door = door } end
            if id and (G.inter[id] or G.saved[id] or G.leaf[id]) and not G.crates[id] then
                if kind == "twin" or kind == "twin_ic" or kind == "twin_wait" then G.twin[id] = true end
                local key = coop8_gimmicks_tree_key(id, kind, G.inter[id] == true)
                local had = key and out[key]
                if had and had.ga ~= ga and had.go and go then
                    if had.on == nil then had.on = is_on(had.go) end
                    if coop8_gimmicks_twin_takes(had.ga, had.on, ga, is_on(go)) then had = nil end
                end
                if key and not had then
                    pcall(function()
                        if (bt:call("getTreeCount") or 0) > 0 then
                            local st = bt:call("getCurrentNodeName", 0)
                            if st and st ~= "" then
                                if not out[key] then n = n + 1 end
                                out[key] = { bt = bt, state = tostring(st), go = go, ga = ga, lic = kind == "twin_ic", door = door == true }
                            end
                        end
                    end)
                end
            end
            ::next_tree::
        end
        bt_ids = keep and seen or {}
    end
    return out, n
end
local REG_KINDS = { "app.RegisterFsmStateSet", "app.RegisterFsmStateCheck" }
-- part: 1 or 2, one of the two kinds a frame (seen: kept from the first to the second); nil: both now
local function read_regs(out, n, part, seen)
    -- The story's set / check registers (2026-11-30, profile: 260 of them with 311 entries in the village; naming every
    -- target each look cost 8-12 ms). Per entry (its register's address and its index) the target's id is kept once
    -- known, false for a target that is no prop of ours (not a set model with a tree: not looked at again), nothing
    -- for an entry without a live target (looked at again each time). A kept prop's target is still read each look:
    -- TargetObj is a GameObjectRef, read here it gives the live object, or nil once the prop is gone. (The data's cached
    -- "Target" field can still point at a destroyed object: get_Name on it threw 15,000 game exceptions in ten
    -- minutes, 2026-11-27.) The same refresh rules as the trees above.
    local now, keep = os.clock(), steady_now()
    if not keep or reg_t < 0 then reg_ids, reg_params, reg_t = {}, {}, now end
    if part ~= 2 then reg_look = reg_look + 1 end
    seen = seen or { {}, {} }
    local ids_seen, params_seen = seen[1], seen[2]
    for _, tn in ipairs(part and { REG_KINDS[part] } or REG_KINDS) do
        local list = find_all(tn)
        if not list then return nil end
        for _, c in ipairs(list) do
            local params = safe(c.get_field, c, "parameter")       -- (read every look: never a kept list)
            local pa = params and params:get_address()
            local again = pa ~= nil and coop8_gimmicks_renew(pa, reg_look)
            local cnt = pa and not again and reg_params[pa] or nil
            if pa and not cnt then cnt = safe(params.call, params, "get_Count") or 0 end
            if pa then params_seen[pa] = cnt end
            for i = 0, (cnt or 0) - 1 do
                local key = pa .. "." .. i
                local id = nil
                if not again then id = reg_ids[key] end
                if id == false then ids_seen[key] = false
                elseif id and (out[id] or G.twin[id]) then ids_seen[key] = id        -- (read above already)
                else
                    local d = safe(params.call, params, "get_Item", i)
                    local tgt = d and safe(d.get_field, d, "TargetObj")
                    local bt = nil
                    if tgt and id == nil then
                        local name = safe(tgt.call, tgt, "get_Name")
                        if name and not coop8_gimmicks_shared_name(name) then id = false
                        elseif name then
                            local p = safe(function() return tgt:call("get_Transform"):call("get_Position") end)
                            bt = safe(tgt.call, tgt, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                            if not bt then id = false
                            elseif p then id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z) end
                        end
                    end
                    if id ~= nil then ids_seen[key] = id end
                    -- (a prop with two trees is its motion tree's alone, read above: getComponent gives its logic tree)
                    if tgt and id and not out[id] and not G.twin[id] then
                        bt = bt or safe(tgt.call, tgt, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                        -- a prop whose tree isn't loaded yet throws on getCurrentNodeName (450 game exceptions in one
                        -- house walk): ask how many trees it has first
                        local nt = bt and safe(bt.call, bt, "getTreeCount") or 0
                        local st = nt > 0 and safe(bt.call, bt, "getCurrentNodeName", 0) or nil
                        if st and st ~= "" then out[id] = { bt = bt, state = tostring(st) } n = n + 1 end
                    end
                end
            end
        end
    end
    if part ~= 1 then
        if keep then reg_ids, reg_params = ids_seen, params_seen else reg_ids, reg_params = {}, {} end
        G.props = n
    end
    return out, n
end
local function read_props()
    local out, n = read_trees()
    return read_regs(out, n)
end
coop8_gimmick_states = function()
    local t, out = read_props() or {}, {}
    for id, p in pairs(t) do out[id] = p.state end
    return out
end

-- Barricades (2026-11-29, playtest: the planks the friend kicked down stayed in the owner's game, blocking). A
-- kick is a small scripted event on the barricade's InteractEvent child whose actions switch the colliders off, hide
-- the planks and show the Break3_After pieces; copying the barricade's tree to "End" doesn't run it. So a barricade
-- that the friend's game took to End gets those effects here - only a kicked kind (KickCheck in its tree).
local function break_barricade(go, id)
    local col = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
    if col then pcall(col.call, col, "set_Enabled", false) end
    pcall(go.call, go, "set_DrawSelf", false)
    local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
    local n = 0
    while ch and n < 40 do
        n = n + 1
        local g = safe(ch.call, ch, "get_GameObject")
        local nm = g and safe(g.call, g, "get_Name")
        if nm and nm:find("^Break%d*_After$") then pcall(g.call, g, "set_DrawSelf", true) end      -- Break3_After...
        ch = safe(ch.call, ch, "get_Next")
    end
    log(id .. ": barricade broken here too (the friend's kick)")
end
-- What the game saves of a prop is the state its tree's marker actions named last (app.PropsSaveStateMarkerAction.EndStateName ->
-- PropsBehaviorTreeSave), not where its tree is, and many finished states are named by the state BEFORE them (2026-12-23, bots: a lever
-- pulled by the friend stood at End here and was saved as untouched). Set straight to such a state, it is named here as well.
local marks_of = {}                -- object name -> the states its tree would save
local function saved_names(bt, name)
    if marks_of[name] then return marks_of[name] end
    local out = {}
    local ok = pcall(function()
        for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            for _, a in ipairs(nd:get_actions() or {}) do
                if a:get_type_definition():get_full_name() == "app.PropsSaveStateMarkerAction" then out[tostring(a:get_field("EndStateName"))] = true end
            end
        end
    end)
    if ok then marks_of[name] = out end
    return out
end
-- the state to name for the save, or nil. (A key door's tree names EndFromSave as it opens and goes on to End.) Pure.
function coop8_gimmicks_mark(names, state)
    if not names or not state then return nil end
    if names[state] then return state end
    return state == "End" and names.EndFromSave and "EndFromSave" or nil
end
local function mark_saved(bt, id, state, names)
    local go = safe(bt.call, bt, "get_GameObject")
    local c = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave"))
    local own = c and safe(c.get_field, c, "SaveBehaviorTreeComponent")
    if not own or own:get_address() ~= bt:get_address() then return end          -- (not the tree the game saves)
    local name = coop8_gimmicks_mark(names or saved_names(bt, tostring(safe(go.call, go, "get_Name"))), state)
    if name and not pcall(c.call, c, "AddPropsBehaviorTreeMarker", name, 0) then log(id .. ": " .. name .. " not marked for the save") end
end
-- a tree standing at `state` stays there until something else moves it (no way on from it). false when it can't be told
local function leads_nowhere(bt, state)
    local found, on = false, false
    local ok = pcall(function()
        for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            if tostring(nd:get_name()) == state then found, on = true, on or #nd:get_states() > 0 end
        end
    end)
    return ok and found and not on
end
-- A state that takes the player for a scene (app.InteractEventSet: the lever in the reservoir's lift, "Event_Up"): only its own player's. The
-- friend's took ours to the lever and held them there while our car left without them; their game then waited for good, no chapter loaded
-- (bots 2026-12-28, 2 of 4 rides up). The state it ends in comes over by itself. Pure: a state's action types.
function coop8_gimmicks_takes_player(acts)
    for _, a in ipairs(acts) do if a == "app.InteractEventSet" then return true end end
    return false
end
local takes_of = {}                -- "<prop's name>/<state>" -> its state takes the player
local function takes_player(bt, id, state)
    local key = tostring(id:match("^([^@]+)")) .. "/" .. state
    if takes_of[key] == nil then
        local ok, r = pcall(function()
            for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
                if tostring(nd:get_name()) == state then
                    local acts = {}
                    for _, a in ipairs(nd:get_actions() or {}) do acts[#acts + 1] = a:get_type_definition():get_full_name() end
                    return coop8_gimmicks_takes_player(acts)
                end
            end
        end)
        if not ok or r == nil then return false end                        -- (not told: asked again)
        takes_of[key] = r
    end
    return takes_of[key]
end
local function set_state(p, id, state, why)
    if coop8_gimmicks_state_own(state) then return end                     -- (an older game still sends them)
    if coop8_lift_keeps and safe(coop8_lift_keeps, id, p.state, state) == true then       -- (a lift's own call button or shaft door: coop8_lift.lua)
        log(id .. ": friend's " .. state .. ": our lift is our own, ours stays " .. tostring(p.state))
        return
    end
    if takes_player(p.bt, id, state) then log(id .. ": friend's " .. state .. " is their own player's scene, not taken") return end
    if id:sub(-2) ~= "#P" then
        local own, _, over = slot_state_own(id, { bt = p.bt, lic = p.lic, state = state })
        if own then return end
        if over then G.slotend_pending[id .. "/-"] = { t = os.clock(), state = state } return end      -- (set by poll_slots, once it may)
    end
    if id:sub(-2) == "#P" and not coop8_gimmicks_p_carry(state, p.state, state == "End" and leads_nowhere(p.bt, p.state)) then return end     -- (forward only, no events)
    if p.lic then                    -- a prop's logic tree ("<id>#L", see tree_kind): at rest only, never mid-way here
        local acc = coop8_gimmicks_logic_accept(p.state, state)
        if acc == "same" then mark_saved(p.bt, id, state) return end
        if acc ~= "apply" then
            log(id .. ": friend's " .. state .. " not taken (" .. (acc == "busy" and ("ours is at " .. p.state) or "not at rest") .. ")")
            return
        end
        local real = coop8_gimmicks_state_here(state, function(n) return safe(p.bt.call, p.bt, "hasNode(System.String)", n) == true end)
        if not real then log(id .. ": no state " .. state .. " here") return end
        state = real
        local now = os.clock()
        G.applying[id] = { state = state, t = now }
        G.applying[id:sub(1, -3)] = { state = "-", t = now }     -- its motion tree follows by itself: not sent back
        local ok = pcall(p.bt.call, p.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", state, 0, nil)
        if ok then mark_saved(p.bt, id, state) end
        G.applied = G.applied + 1
        log(id .. ": " .. p.state .. " -> " .. state .. " (" .. why .. "), ok=" .. tostring(ok))
        -- a kicked barricade (sm83_252_WoodBaricade_00_Break3_00) has both trees: its kick is its logic's (below)
        if ok and state == "End" and p.go and safe(p.bt.call, p.bt, "hasNode(System.String)", "KickCheck") == true then
            break_barricade(p.go, id:sub(1, -3))
        end
        return
    end
    if p.state == state then mark_saved(p.bt, id, state) return end          -- (the world check asks when only the save differs)
    -- never back from a finished state to its own base: the friend's late "Open" took the crest gate here from
    -- Open_PE back to Open (it replayed the opening; bot B 2026-11-29). The gate now opens by its own flow on each
    -- side (item-use slots below), so the two games' "Open" can cross.
    if p.state == state .. "_PE" then return end
    -- A "finished" state (..._PE: the crest gate's sm80_075_Gimmick_Open_PE) is reached through its base state, whose
    -- animation plays to the end first. Set straight away, the gate's open clip restarted at frame 0 - shut, with
    -- its colliders (playtest 2026-11-29: the owner couldn't pass the gate the friend opened; bot B: Open -> frame
    -- 350 open, then Open_PE -> frame 0). So the base state is played and the prop gets to _PE itself.
    local base = state:match("^(.-)_PE$")
    if base and base ~= "" and safe(p.bt.call, p.bt, "hasNode(System.String)", base) == true then
        if p.state == base then return end                   -- it is on its way
        log(id .. ": friend's " .. state .. " -> playing " .. base .. " to get there")
        state = base
    end
    local real = coop8_gimmicks_state_here(state, function(n) return safe(p.bt.call, p.bt, "hasNode(System.String)", n) == true end)
    if not real then log(id .. ": no state " .. state .. " here") return end
    state = real
    G.applying[id] = { state = state, t = os.clock() }
    -- (a prop's puzzle logic, "<id>#P": its motion tree follows by itself, not sent back)
    if id:sub(-2) == "#P" then G.applying[id:sub(1, -3)] = { state = "-", t = os.clock() } end
    local ok = pcall(p.bt.call, p.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", state, 0, nil)
    if ok then mark_saved(p.bt, id, state) end
    -- only barricades that are kicked down (their tree has KickCheck): the window barricades Ethan puts up himself
    -- (sm83_258, PropsBarricadeWindowAddableParam) also end in "End", meaning boards PLACED (bot B, 2026-11-29)
    if ok and state == "End" and p.go and safe(p.bt.call, p.bt, "hasNode(System.String)", "KickCheck") == true then break_barricade(p.go, id) end
    G.applied = G.applied + 1
    if ok and p.go and coop8_gimmicks_tool_start then
        local tok, terr = pcall(coop8_gimmicks_tool_start, p.go, state)
        if not tok then log("tool start error: " .. tostring(terr)) end
    end
    log(id .. ": " .. p.state .. " -> " .. state .. " (" .. why .. "), ok=" .. tostring(ok))
end

-- Item pickups (2026-11-27): in third person picking something up plays no body animation at all (the bot's
-- forced pickup: start/end counts went 0 -> 1, nothing on any motion layer). So the friend sees a reach: we send
-- where we picked something up, their game plays the hand gesture on our body (coop8_ghost_gesture).
--   wpick <x> <y> <z>
G.pick_counts = G.pick_counts or {}
local pick_t = 0
function poll_pickups(now)
    if now - pick_t < 0.5 then return false end     -- (as often as when it ran inside poll, before it got its own turn)
    pick_t = now
    local seen = {}
    for _, c in ipairs(find_all("app.InteractItemGet") or {}) do
        pcall(function()
            local a = c:get_address()
            local n = c:call("GetStartInteractNum") or 0
            local was = G.pick_counts[a]
            seen[a] = n
            if was and n > was and coop8_send_event then
                local p = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
                coop8_send_event(string.format("wpick %.2f %.2f %.2f", p.x, p.y, p.z))
            end
        end)
    end
    G.pick_counts = seen
end
local function friend_near(x, y, z, r)
    local s = coop8_friend_pos and coop8_friend_pos(os.clock())
    return s and (s.px - x) ^ 2 + (s.pz - z) ^ 2 < r * r and math.abs(s.py - y) < 2.5
end

-- The set model a game object belongs to - itself or up to SET_UP levels up (an interaction: sm.../InteractNormal; an
-- event's controller: sm.../InteractEvent/PlayerControl) - with its logic tree (its own via.behaviortree.BehaviorTree,
-- not its motion tree): "<id>#L", the tree. nil when it is under none.
local SET_UP = 4
local function logic_tree(go)
    local cs = safe(go.call, go, "get_Components")
    for _, c in ipairs(cs and safe(coop8_elements, cs) or {}) do
        if safe(function() return c:get_type_definition():get_full_name() end) == "via.behaviortree.BehaviorTree" then return c end
    end
    return nil
end
local function set_model_of(g)
    for _ = 0, SET_UP do
        if not g then return nil end
        local name = safe(g.call, g, "get_Name")
        local bt = name and name:match("^sm%d+_") and logic_tree(g)
        if bt then
            local p = safe(function() return g:call("get_Transform"):call("get_Position") end)
            if not p then return nil end
            return string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z) .. "#L", bt
        end
        local tr = safe(g.call, g, "get_Transform")
        local par = tr and safe(tr.call, tr, "get_Parent")
        g = par and safe(par.call, par, "get_GameObject")
    end
    return nil
end
-- (review 2026-12-02: by the controller's place - half a metre around it - stacked drawers each took the one opened
-- as theirs, and a passage next to a prop could go out shut)
function coop8_gimmicks_jack_prop(g) return (set_model_of(g)) end

-- Our player, for the props' logic (see tree_kind): its place, whether an event has it (layer 0 jacked) and the prop
-- that event's controller is under (coop8_weapons' jack_go_for: the MotionJackFsm2 that has our player).
local function player_go()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
local function our_player()
    local go = player_go()
    local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
    if not p then return nil end
    local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l0 = mo and safe(mo.call, mo, "getLayer", 0)
    local me = { x = p.x, y = p.y, z = p.z, jacked = l0 ~= nil and safe(l0.call, l0, "get_Jacked") == true }
    if me.jacked and jack_go_for then
        local jg = safe(jack_go_for, go)
        me.jprop = jg and set_model_of(jg) or nil
    end
    return me
end
-- One look at a prop's logic ("<id>#L"): our player's interaction with it is our press on it (on_success, below) or
-- the prop's own controller having our player; once our player is free and the prop at rest, its state goes to the
-- friend (coop8_gimmicks_logic_decide).
local function logic_look(id, p, me, now)
    local act = G.lact[id]
    if not act then
        if me.jacked and me.jprop == id then
            G.lact[id] = { t = now }
            coop8_gimmicks_logic_track(G.lact[id], true, me.x, me.y, me.z)
            log(id .. ": its event has our player")
        end
        return
    end
    -- after our press, the event that has our player is the prop's: where it took our player (a passage carries us off)
    coop8_gimmicks_logic_track(act, me.jacked, me.x, me.y, me.z)
    local d = coop8_gimmicks_logic_decide(act, p.state, me.jacked, me.x, me.y, me.z, now, p.door)
    if d == "wait" then return end
    G.lact[id] = nil
    if d == "send" and not G.muted[id] then
        local st = p.state:gsub("%s", "_")
        if coop8_send_event then coop8_send_event("fsm " .. id .. " " .. st) G.sent = G.sent + 1 end
        G.lsent[id] = st
        log(id .. ": " .. st .. " (our player's), sent")
    elseif d == "passage" then
        local ex, ey, ez = act.ex or me.x, act.ey or me.y, act.ez or me.z
        log(string.format("%s: %s, but its event carried our player %.1f m: a passage, each player's own (not sent)", id, p.state,
            math.sqrt((ex - act.x) ^ 2 + (ey - act.y) ^ 2 + (ez - act.z) ^ 2)))
    end
end

-- Our press on a prop: the game confirms an interaction with OnSuccessInteract(the player) on its InteractNormal, under
-- the set model (set_model_of; a real button press goes through it, bot A 2026-12-02). Kept: "<id>#L" -> { t, from =
-- the prop's logic state then }. The hook stays for the game's life (one, made by the first load); each load's handler
-- replaces the last.
function coop8_gimmicks_on_success(inter, who)
    if coop8_gimmicks_gen ~= GEN then return end
    local mine = player_go()
    if who and mine and who:get_address() ~= mine:get_address() then
        log("an interaction confirmed for " .. tostring(safe(who.call, who, "get_Name")) .. ", not our player: not ours")
        return
    end
    pcall(function()                      -- (where: for the item slots, see slot_used)
        local at = inter:call("get_GameObject"):call("get_Transform"):call("get_Position")
        G.last_press = { t = os.clock(), x = at.x, y = at.y, z = at.z }
    end)
    if coop8_lift_on_press then pcall(coop8_lift_on_press, inter and safe(inter.call, inter, "get_GameObject")) end      -- (a lift's button)
    local key, bt = set_model_of(inter and safe(inter.call, inter, "get_GameObject"))
    if not key then return end
    local now = os.clock()
    for k, a in pairs(G.lact) do if now - a.t > LOGIC_ACT_FOR then G.lact[k] = nil end end
    local st = (safe(bt.call, bt, "getTreeCount") or 0) > 0 and safe(bt.call, bt, "getCurrentNodeName", 0) or nil
    local from = st and st ~= "" and tostring(st) or G.known[key]
    G.lact[key] = { t = now, from = from }
    if key:find("^sm83_219_Shelf") then G.sh_press[key:gsub("#%a$", "")] = now end      -- (see shelf_poll)
    log(key .. ": our press (at " .. tostring(from) .. ")")
end
if not coop8_gimmicks_success_hooked then
    local m = sdk.find_type_definition("app.InteractNormal")
    m = m and m:get_method("OnSuccessInteract(via.GameObject)")
    if m then
        coop8_gimmicks_success_hooked = true
        sdk.hook(m, function(args)
            local h = coop8_gimmicks_on_success
            if h then pcall(function() h(sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])) end) end
        end, function(r) return r end)
    else
        log("app.InteractNormal.OnSuccessInteract not found: our presses on props go unseen (their events still count)")
    end
end

local poll_t = 0
local tree_cur, tree_n = nil, 0
local function poll(now)                  -- one turn: the trees
    if now - poll_t < POLL_EVERY then return false end
    poll_t = now
    tree_cur, tree_n = read_trees()
end
-- The friend's changes from before a prop was loaded here go in PENDING_PER_LOOK at a time, once this game has
-- settled (2026-11-30: the friend's game, back in the barn siege after a rejoin, got 14 of them in one frame - two
-- shelves' move events, the barricade door's state - with three story steps and a lycan's death in the same second,
-- and crashed 0.6 s later; bot B had crashed the same way after 10 of the friend's enemies came out in one frame).
local PENDING_PER_LOOK = 2
local untouched                           -- (below, with the re-sync)
-- a copy that still looks untouched: a prop's logic tree ("<id>#L") at InteractCheck, any other by its state's name
local function looks_untouched(p)
    if p.lic then return p.state == "InteractCheck" end
    return untouched(p.state)
end
local reg_seen = nil
local function poll_regs_set(now)         -- the next turn: the registers of one kind
    if not tree_cur then return false end
    reg_seen = { {}, {} }
    tree_cur, tree_n = read_regs(tree_cur, tree_n, 1, reg_seen)
end
local function poll_regs(now)             -- the next: those of the other kind, then what changed
    if not tree_cur or not reg_seen then return false end
    local cur = read_regs(tree_cur, tree_n, 2, reg_seen)
    tree_cur, reg_seen = nil, nil
    if not cur then return end
    local pending_left = settled_now() and PENDING_PER_LOOK or 0
    local steady = load_over(now)         -- (the load still putting saved states back isn't anyone's doing)
    local me = nil                        -- our player, read once (for the props' logic)
    for id, p in pairs(cur) do
        local was = coop8_gimmicks_known_state(G.known[id], G.known_ga[id], p.ga)
        local ap = G.applying[id]
        if ap and now - ap.t > APPLY_GUARD then G.applying[id] = nil ap = nil end
        -- (a prop's logic isn't counted: it goes out only after our own player's interaction, never by itself, and a
        -- drawer opened and shut twice is 8 changes)
        local own, slot = coop8_gimmicks_state_own(p.state), nil
        if was ~= nil and was ~= p.state and not own and id:sub(-2) ~= "#P" then own, slot = slot_state_own(id, p) end
        if was ~= nil and was ~= p.state and not ap and not G.muted[id] and not p.lic and not own and not slot then
            local h = G.flips[id] or {}
            h[#h + 1] = now
            while #h > 0 and now - h[1] > 30 do table.remove(h, 1) end
            G.flips[id] = h
            if #h > 5 then G.muted[id] = true log(id .. ": changes by itself (" .. #h .. " times in 30 s), not shared") end
        end
        if p.lic then                       -- a prop's logic: only at rest, after our own player's interaction
            if me == nil then me = our_player() or false end
            if me then logic_look(id, p, me, now) end
        elseif was ~= nil and was ~= p.state and not own and not ap and not G.muted[id] and (not G.pending[id] or G.pending_sync[id]) and steady
            and (id:sub(-2) ~= "#P" or coop8_gimmicks_p_carry(p.state, nil)) then
            G.pending[id], G.pending_sync[id] = nil, nil                    -- (a re-sync line still waiting: ours is newer)
            if coop8_send_event then coop8_send_event("fsm " .. id .. " " .. p.state:gsub("%s", "_")) G.sent = G.sent + 1 end
            G.mine = G.mine or {}
            G.mine[id] = p.state:gsub("%s", "_")
        end
        local want = G.pending[id]          -- the friend set it before the prop was loaded here (or before we settled)
        if want and pending_left > 0 and coop8_alive(p.bt) then     -- (found up to two frames ago)
            local sync = G.pending_sync[id]
            -- a re-sync line goes only onto a copy that still looks untouched
            if (p.state or ""):gsub("%s", "_") == want
                or (sync and not ((looks_untouched(p) or id:sub(-2) == "#P") and not G.muted[id])) then
                G.pending[id], G.pending_sync[id] = nil, nil                -- (nothing to do: takes no turn)
            else
                pending_left = pending_left - 1
                G.pending[id], G.pending_sync[id] = nil, nil
                set_state(p, id, want, sync and "friend's, re-sync" or "friend's, from before it loaded here")
            end
        end
    end
    local known, known_ga = {}, {}
    for id, p in pairs(cur) do known[id], known_ga[id] = p.state, p.ga end
    G.known, G.known_ga = known, known_ga
end

-- The world check (coop8_check.lua) asks what this driver would send now for a saved prop's component (its
-- PropsBehaviorTreeSave or PropsConfigure, or a crate box's PhysicsRigidbody): the line ("crate <id>", "fsm <id>
-- <state>", and a second "fsm <id>#L <state>" for a prop's logic our own player left at rest), false for a prop of
-- ours that isn't shared (muted, a cutscene actor's, the knife tutorial's crate, a logic tree our player never used
-- - a passage's -, nothing readable now), nil for an object that is no prop of ours or a crate still whole here.
-- shared = true: only whether this prop is shared at all (true / false / nil: can't say), whatever its state - the
-- check asks the loser's own copy when the winner's can't be asked (final review 2026-12-07)
function coop8_gimmicks_event_for(c, shared)
    if coop8_gimmicks_gen ~= GEN or not c then return nil end
    local _, go = owner_addr(c)
    if not go then return nil end
    local box = sdk.typeof("app.PropsBreakItemBoxParam")
    local tn = safe(function() return c:get_type_definition():get_full_name() end)
    if tn == "app.Spawn.PropsSpawnInfo" then
        -- a crate's or cage's spawn spot (where the game saves its break): a cage by its spot's id, a crate by the
        -- live crate standing there now (none: nothing to say)
        if (safe(go.call, go, "get_Name") or ""):find("HangingCage", 1, true) then
            local id = coop8_gimmicks_cage_id and safe(coop8_gimmicks_cage_id, go)
            if not id then return nil end
            if shared then return true end
            local done = G.cage_broken[id] or safe(c.get_field, c, "PastSpawnItem") == true
            return done and ("cage " .. id) or false
        end
        local inst = safe(c.call, c, "get_spawnInstance")
        if not (inst and safe(inst.call, inst, "get_UpdateSelf") == true and safe(inst.call, inst, "getComponent(System.Type)", box)) then
            return nil
        end
        go = inst
    elseif tn == "app.PhysicsRigidbody" then
        local g = go                          -- a crate's box: the crate (its set model, up to 3 levels up)
        for _ = 1, 3 do
            if safe(g.call, g, "getComponent(System.Type)", box) then break end
            local tr = safe(g.call, g, "get_Transform")
            local par = tr and safe(tr.call, tr, "get_Parent")
            g = par and safe(par.call, par, "get_GameObject")
            if not g then return nil end
        end
        if not safe(g.call, g, "getComponent(System.Type)", box) then return nil end
        go = g
    end
    local name = safe(go.call, go, "get_Name")
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    if name and p and coop8_lift_own and safe(coop8_lift_own, name, string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)) == true then
        return false                                                       -- (each game's own lift: coop8_lift.lua)
    end
    if not (name and p) or not name:match("^sm%d+_") then return nil end
    if not coop8_gimmicks_shared_name(name) then return false end          -- (the altar's masks: coop8_rose.lua's)
    local id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)
    if safe(go.call, go, "getComponent(System.Type)", box) then
        if not coop8_gimmicks_crate_shared(id) then return false end
        if shared then return true end
        -- "crate <id>" breaks the friend's: only for a crate broken here (final review 2026-12-07); whole: nothing yet
        local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        local node = bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 and safe(bt.call, bt, "getCurrentNodeName", 0)
        if G.crate_broken[id] or node == "Broken" then return "crate " .. id end
        return nil
    end
    if name:match("c%d+e%d+") then return false end
    if not (G.saved[id] or G.inter[id]) then return nil end
    if G.muted[id] then return false end
    if shared then return true end
    local cur = read_props() or {}
    local m, l, pz = cur[id], cur[id .. "#L"], cur[id .. "#P"]
    local lines = {}
    if m then lines[#lines + 1] = "fsm " .. id .. " " .. (m.state:gsub("%s", "_")) end
    if l and G.lsent[id .. "#L"] == (l.state:gsub("%s", "_")) then
        lines[#lines + 1] = "fsm " .. id .. "#L " .. (l.state:gsub("%s", "_"))
    elseif pz and not G.muted[id .. "#P"] and coop8_gimmicks_p_carry(pz.state, nil) then
        lines[#lines + 1] = "fsm " .. id .. "#P " .. (pz.state:gsub("%s", "_"))
    end
    if #lines == 0 then return false end
    return lines[1], lines[2]
end

coop8_resync_providers = coop8_resync_providers or {}
-- A state that looks untouched (closed, initial, default...) versus one that looks done (open, broken, ended...):
-- after a link restart, each game sends its props in a done-looking state, and the other applies them only where its
-- own copy still looks untouched (2026-11-27: a closet opened and a crate broken before interactables were shared
-- stayed "Open_PE"/"Broken" in the owner's game and "Close_PE"/"Init" in the bot's).
untouched = function(st)
    st = tostring(st)
    -- done-looking words first ("Closet_00_Open_PE" is open, though "Closet" contains "Close", 2026-11-27)
    if st:find("Open") or st:find("Broken") or st:find("Break") or st:find("End") or st:find("Burn") and not st:find("NoBurn")
        or st:find("Down") or st:find("After") or st:find("Used") or st:find("Get") or st:find("Clear") then return false end
    return st:find("Init") or st:find("Default") or st:find("Close[_%s]") or st:find("Close$") or st:find("Before")
        or st:find("Wait") or st:find("Idle") or st:find("Lock") or st:find("Off") or st:find("Normal") or st:find("NoPlay")
        or st:find("NoBurn") or st == "0"
end
coop8_gimmick_untouched = untouched
-- What a prop's puzzle logic ("<id>#P") carries: a finished-looking state, never an event (set here, an event plays on
-- this game's player: the album, 2026-11-30) or a jack; onto a copy here that still looks untouched (forward only).
-- A logic tree's untouched words also take Closed and ...Check (ItemSetCheck: waiting for its item).
local function p_untouched(st)
    st = tostring(st)
    return untouched(st) or st == "Closed" or st == "Close" or st:find("Check$") ~= nil
end
-- rests: ours leads nowhere by itself (leads_nowhere). Then the friend's End is taken too, whatever ours is called: the TV in the
-- stronghold's cell stayed lit at MessageStart in the other game (bots 2026-12-24). One that moves on (a gate still opening) is left
-- to get there.
function coop8_gimmicks_p_carry(friend, ours, rests)
    friend = tostring(friend or "")
    if friend == "" or p_untouched(friend) then return false end
    if friend:find("Event") or friend:find("Jack") then return false end
    if ours == nil then return true end
    if ours == friend then return false end
    if p_untouched(ours) then return true end
    return rests == true and friend == "End" and not (tostring(ours):find("Event") or tostring(ours):find("Jack")) and true or false
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local out = {}
    for id, p in pairs(read_props() or {}) do
        local st = (p.state:gsub("%s", "_"))
        -- a prop's logic ("<id>#L"): only the rest state our own player's interaction left it in (a passage's, the
        -- story's or one the friend's game set isn't ours to send)
        local ours = (p.lic and G.lsent[id] == st) or (not p.lic and not untouched(p.state))
        if not G.muted[id] and ours then out[#out + 1] = "fsmsync " .. id .. " " .. st end
    end
    return out
end

coop8_event_handlers = coop8_event_handlers or {}
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "wpick fsm fsmsync crate cage useslot slotend prog keydoor gsuccess gshelf gbroken drawer") end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local px, py, pz = text:match("^wpick (%S+) (%S+) (%S+)$")
    if px then
        if coop8_ghost_gesture and friend_near(tonumber(px), tonumber(py), tonumber(pz), 2.5) then pcall(coop8_ghost_gesture, 3160, 1.0) end
        return
    end
    local sid, sstate = text:match("^fsmsync (%S+) (%S+)$")
    if sid then
        -- always in turn, once settled (see poll_regs): a re-sync has a line for every prop the friend used, and each line
        -- taken at once read every prop here, and could set many in one frame (2026-12-22)
        G.pending[sid], G.pending_sync[sid] = sstate, true
        return
    end
    local id, state = text:match("^fsm (%S+) (%S+)$")
    if not id then return end
    -- the friend opened / closed something they stand at: their body reaches for it
    if G.inter[id] and coop8_ghost_gesture then
        local x, y, z = id:match("@(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)$")
        if x and friend_near(tonumber(x), tonumber(y), tonumber(z), 2.5) then pcall(coop8_ghost_gesture, 3160, 1.0) end
    end
    -- not settled yet (just after a load): in turn, once settled, two a look (review 2026-11-30: the friend's backlog
    -- reaches us on the "press F" screen already, and props that were loaded got it all in one frame)
    if not settled_now() then G.pending[id], G.pending_sync[id] = state, nil return end
    local cur = read_props()
    local p = cur and cur[id]
    if p then
        G.pending[id], G.pending_sync[id] = nil, nil                        -- (an older line still waiting: this one is newer)
        set_state(p, id, state, "friend's")
    else G.pending[id], G.pending_sync[id] = state, nil end
end

-- Crates (2026-11-27, two bots in the village, crates sm83_015 at 58.1,-34.4,131.2 and 63.1,-33.1,121.0).
-- A real knife break: the crate's behaviour tree goes Init -> "Broken", the InteractNormal child switches off and
-- the "<name>_PhysicsWoodbox_00_Break" child breaks into pieces. Its drop is an item spawn point
-- (st10_ItemSet_ResourceItem_Separetor_<n>/ItemSpawnInfoRandomDrop_<n>, the same one in both games), so it comes
-- out in both and coop8_items.lua shares who picks it up: nothing is handed out twice.
-- (2026-11-29, playtest + bot B) The 11-27 way (setting the tree to "Broken" and nothing else) was wrong, and two
-- things made the friend's breaks land without breaking anything, though the log said "broken here too ... ok=true"
-- every time:
--  * Crates are pool objects. Each crate spot is an app.Spawn.PropsSpawnInfo; the game hands the spots near the
--    player a few pooled sm83_015 objects, and a spot it fills again can keep the object that stood there before. So
--    two objects can share one name@position: the live one (GameObject.UpdateSelf true, owned by the spot) and a
--    stale one, whose tree ignores node changes. The list kept whichever it read last. Only live objects count now.
--  * Setting the tree alone isn't a break. The box is the child "<name>_PhysicsWoodbox_00_Break"
--    (PropsBreakItemBoxParam.BreakablePhysicsRigidBodyGameObject, app.PhysicsRigidbody): the knife breaks THAT (its
--    mesh goes off, its "Break_After" pieces come out), and the game does the rest by itself (traced): the tree goes
--    Init -> "Broken", PropsOrder.PropsBreakSet / PropsSuccessGimmickSet run (PropsConfigure.OnPropsBreak /
--    OnPropsGimmickSet), the drop spawns, and the spot is finished when the object goes back to the pool. After the
--    tree-only "break" the box stayed whole on screen (and could no longer be knifed: its tree was past Init), there
--    was no drop, and the game put a whole crate back on the spot later. The friend's break is now the knife's way in:
--    PhysicsRigidbody.startBreak(<box position>) - same look, same calls, spot completed (bot B, PropsSpawnInfo_
--    ItemBoxNormal_V_001). Tree + PropsBreakSet + PropsSuccessGimmickSet without the box gave the status, the drop and
--    the finished spot but no pieces: that is only the fallback for a crate without a breakable box.
--   crate <name@x,y,z>       one game broke it; the other breaks its own (now, or when that crate is live there)
-- (playtest 2026-12-05) The crate the knife tutorial asks for ("sm83_015_Tutorial") is each game's own: the friend had
-- just picked up the knife when the owner's break broke the friend's crate by its box (not by the friend's knife), and
-- the friend's tutorial, waiting for a knife hit on a crate that was gone (and stays broken in its saves), held its
-- inventory shut for the rest of the session and after every load. Such a crate is never told to the friend nor broken
-- for the friend (coop8_items.lua lets go of an inventory that a stuck tutorial still holds).
function coop8_gimmicks_crate_shared(id)
    return not tostring(id):match("^[^@]*Tutorial")
end
local CRATE_PENDING_FOR = 1800
G.crate_state, G.crate_pending, G.crate_applying = G.crate_state or {}, G.crate_pending or {}, {}
G.crate_broken = G.crate_broken or {}      -- id -> true: broken in this game this session (ours or the friend's)
local function crates_now()
    local out = {}
    for _, c in ipairs(find_all("app.PropsBreakItemBoxParam") or {}) do
        pcall(function()
            local go = c:call("get_GameObject")
            if go:call("get_UpdateSelf") ~= true then return end                               -- stale or pooled
            local p = go:call("get_Transform"):call("get_Position")
            if math.abs(p.x) + math.abs(p.y) + math.abs(p.z) < 0.01 then return end       -- not placed (pooled)
            local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return end
            local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), p.x, p.y, p.z)
            local node = safe(bt.call, bt, "getCurrentNodeName", 0)
            local boxgo = safe(c.get_field, c, "BreakablePhysicsRigidBodyGameObject")
            local box = boxgo and safe(boxgo.call, boxgo, "getComponent(System.Type)", sdk.typeof("app.PhysicsRigidbody"))
            local e = out[id]
            if not e then e = { list = {} } out[id] = e end
            e.list[#e.list + 1] = { bt = bt, pc = go:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure")), box = box, node = node }
            if e.node == nil or node == "Broken" then e.node = node end          -- broken if any live one is
        end)
    end
    return out
end
local function break_crate(id, c, why)
    if c.node == "Broken" then G.crate_broken[id] = true return true end
    local all_ok, any = true, false
    for _, o in ipairs(c.list) do
        if safe(o.bt.call, o.bt, "hasNode(System.String)", "Broken") ~= true then
            log("crate " .. id .. ": no Broken node, left alone")
        elseif o.box and safe(o.box.call, o.box, "get_IsBroken") == true then
            any = true                               -- its box is already breaking: the game is on it
        else
            any = true
            G.crate_applying[id] = os.clock()
            local ok, how = false, "box"
            local bp = o.box and safe(function() return o.box:call("get_GameObject"):call("get_Transform"):call("get_Position") end)
            if bp then ok = pcall(o.box.call, o.box, "startBreak(via.vec3)", Vector3f.new(bp.x, bp.y + 0.3, bp.z)) end
            if not ok then
                how = "tree+order"
                local ok_tree = pcall(o.bt.call, o.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "Broken", 0, nil)
                local order = o.pc and safe(o.pc.call, o.pc, "get_order")
                local ok_break = order ~= nil and pcall(order.call, order, "PropsBreakSet", true, false, false, false)
                local ok_done = order ~= nil and pcall(order.call, order, "PropsSuccessGimmickSet", true)
                ok = ok_tree and ok_break and ok_done
            end
            log(string.format("crate %s: broken here too (%s), by the %s, ok=%s", id, why, how, tostring(ok)))
            all_ok = all_ok and ok
        end
    end
    if any and all_ok then G.crate_broken[id] = true end
    return all_ok
end
local crate_t = 0
local function poll_crates(now)
    if now - crate_t < 0.5 then return false end
    crate_t = now
    local cur = crates_now()
    local left = settled_now() and PENDING_PER_LOOK or 0          -- (as the props' states: an area's crates all broke in one frame)
    for id, c in pairs(cur) do
        local was = G.crate_state[id]
        G.crate_state[id] = c.node
        local mine = not (G.crate_applying[id] and now - G.crate_applying[id] < 5)
        if c.node == "Broken" and was and was ~= "Broken" and mine and coop8_send_event then
            if coop8_gimmicks_crate_shared(id) then
                coop8_send_event("crate " .. id)
                G.crate_broken[id] = true
                log("crate " .. id .. " broken here, told the friend")
            else
                log("crate " .. id .. " broken here (the knife tutorial's: each game breaks its own)")
            end
        end
        local p = G.crate_pending[id]
        if p and now - p > CRATE_PENDING_FOR then G.crate_pending[id] = nil
        elseif p and left > 0 then
            left = left - 1
            if break_crate(id, c, "friend's, waited for it") then G.crate_pending[id] = nil end
        end
    end
end
-- The friend's game after a rejoin: every crate broken here this session. A broken crate's object goes back to the
-- pool once the player walks off, so the live list alone forgets it.
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local seen = {}
    for id, c in pairs(crates_now()) do if c.node == "Broken" then seen[id] = true end end
    for id in pairs(G.crate_broken) do seen[id] = true end
    local out = {}
    for id in pairs(seen) do
        if coop8_gimmicks_crate_shared(id) then out[#out + 1] = "crate " .. id end
    end
    return out
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local id = text:match("^crate (%S+)$")
    if not id then return end
    if not coop8_gimmicks_crate_shared(id) then
        log("crate " .. id .. ": the friend's tutorial crate, ours stays for our knife")
        return
    end
    local c = settled_now() and crates_now()[id]
    if not (c and break_crate(id, c, "friend's")) then G.crate_pending[id] = os.clock() end
end

-- Hanging item cages (2026-11-30, bots A / B in the village, cages 002 and 020 of slot 3's area).
-- A cage is a pooled sm83_207 hung at a cage spot: an app.Spawn.PropsSpawnInfo "PropsSpawnInfo_ItemBoxHangingCage_<n>"
-- in a "st10_ItemSet_ResourceItem_Separetor_<n>" folder, whose get_spawnInstance() is the cage hanging there now (live
-- only near the player; the pool keeps stale copies at the same place). No behaviour tree: its app.PropsHangingCage core
-- takes a shot's damage (PropsDamageController), the cage falls, breaks on the ground (PhysicsRigidbody pieces,
-- PropsOrder.PropsBreakSet / PropsSuccessGimmickSet) and the spot's supply comes out: a normal ResourceItem placement
-- (SpawnInfo_Material_ScrapA_002 ...), so coop8_items.lua already shares who picks it up. From then on the spot's
-- PastSpawnItem is true. So:
--  * our break = a cage spot's PastSpawnItem going false -> true between two looks in play, on the same spot object,
--    and not on the friend's word;
--  * the friend's break = the game's own manual damage on the live cage at that spot, from our player
--    (PropsDamageController.addManualDamage): it falls, breaks and drops its supply as from a shot, 40 m away too; more
--    hits while it falls change nothing (bot B). Not PhysicsRigidbody.startBreak (the crates' way): that shatters a
--    cage in the air, and 40 m away the game never finished that break (no supply, spot not done; bot B).
--   cage <chapter>/<folder>/<spot>   one game broke it; the other breaks its own (once that cage hangs there and the
--                                    game has settled after a load; hit again every CAGE_RETRY s until it is broken)
-- Id: the chapter folder in the spot's folder path ("Chapter2_1": Chapter/Chapter2_1/... in first person,
-- DLCRoot_GE/.../ChapterTPS/Chapter2_1/... in third person), the folder's name and the spot's name. A later chapter's
-- copy of the village can reuse the folder and spot names (review 2026-11-30), so the chapter keeps them apart.
-- A cage broken while not in play (in the last half second before a chapter change's transition) isn't sent.
local CAGE_PENDING_FOR, CAGE_RETRY = 1800, 5
G.cage_state, G.cage_pending, G.cage_friend = G.cage_state or {}, G.cage_pending or {}, G.cage_friend or {}
G.cage_broken = G.cage_broken or {}      -- id -> true: broken in this game this session (ours or the friend's)
local function cage_id(go)
    local f = go:call("get_Folder")
    local chap = ""
    for seg in (safe(f.call, f, "get_Path") or ""):gmatch("[^/]+") do if seg:match("^Chapter%d") then chap = seg .. "/" end end
    return ((chap .. f:call("get_Name") .. "/" .. go:call("get_Name")):gsub("%s", "_"))
end
-- every cage spot now: id -> { addr = the spot object, done = its PastSpawnItem, inst = its cage when it hangs here }
coop8_gimmicks_cage_id = cage_id     -- (for coop8_gimmicks_event_for)
local function cages_now()
    local out = {}
    for _, s in ipairs(find_all("app.Spawn.PropsSpawnInfo") or {}) do
        pcall(function()
            local go = s:call("get_GameObject")
            if not go:call("get_Name"):find("HangingCage", 1, true) then return end
            local id = cage_id(go)
            local inst = safe(s.call, s, "get_spawnInstance")
            if inst and safe(inst.call, inst, "get_UpdateSelf") ~= true then inst = nil end   -- not hanging here now
            local e = { addr = safe(s.get_address, s), done = safe(s.get_field, s, "PastSpawnItem") == true, inst = inst }
            if not out[id] or (inst and not out[id].inst) then out[id] = e end   -- two spots, one id: the live one
        end)
    end
    return out
end
local function cage_player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
-- The friend broke cage `id`: hit ours the way a shot does. True when a hit was tried (its cage hangs here).
local function hit_cage(id, c, why)
    if not c.inst then return false end
    local up = safe(c.inst.call, c.inst, "getComponent(System.Type)", sdk.typeof("app.PropsUpdater"))
    local dc = up and safe(up.get_field, up, "MyPropsDamageController")
    local pl = cage_player()
    if not (dc and pl) then return false end
    local hp = safe(dc.call, dc, "get_maxHealth") or 0
    local ok = pcall(dc.call, dc, "addManualDamage(via.GameObject, System.Single)", pl, math.max(10000.0, hp + 1.0))
    log(string.format("cage %s: hit here too (%s), ok=%s", id, why, tostring(ok)))
    return true
end
local function cage_ready(now)
    return (not coop8_in_play or coop8_in_play()) and (not coop8_settled or coop8_settled(now))
end
-- the friend's break of `id` is over here: broken, or given up
local function cage_settle(id) G.cage_pending[id], G.cage_friend[id] = nil, nil end
local function cage_try(id, c, p, now)
    if c.done then G.cage_broken[id] = true cage_settle(id) return end
    if now - p.t > CAGE_PENDING_FOR then cage_settle(id) return end
    if p.hit and now - p.hit < CAGE_RETRY then return end
    if cage_ready(now) and hit_cage(id, c, "friend's") then p.hit = now end
end
local cage_t = 0
local function poll_cages(now)
    if now - cage_t < 0.5 then return false end
    cage_t = now
    local play = not coop8_in_play or coop8_in_play()
    local cur = cages_now()
    for id, c in pairs(cur) do
        local was = G.cage_state[id]
        G.cage_state[id] = { addr = c.addr, done = c.done, play = play }
        -- ours: seen whole and now broken, both looks in play, on the same spot object (a load brings new ones), and not
        -- a cage the friend broke first (theirs landing here isn't sent back)
        if c.done and was and not was.done and was.play and play and was.addr == c.addr then
            G.cage_broken[id] = true
            if not G.cage_friend[id] and coop8_send_event then
                coop8_send_event("cage " .. id)
                log("cage " .. id .. " broken here, told the friend")
            end
        end
        local p = G.cage_pending[id]
        if p then cage_try(id, c, p, now) end
    end
    for id in pairs(G.cage_state) do if not cur[id] then G.cage_state[id] = nil end end   -- spots gone: forgotten
    for id, p in pairs(G.cage_pending) do                                               -- not in this scene: the clock
        if not cur[id] and now - p.t > CAGE_PENDING_FOR then cage_settle(id) end
    end
end
-- The friend's game after a rejoin: every cage broken here (a broken cage's spot stays done, the session list keeps
-- the ones out of this scene).
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local seen = {}
    for id, c in pairs(cages_now()) do if c.done then seen[id] = true end end
    for id in pairs(G.cage_broken) do seen[id] = true end
    local out = {}
    for id in pairs(seen) do out[#out + 1] = "cage " .. id end
    return out
end
-- The friend's break, only noted: the poll (at most 0.5 s later) looks at the cage. The same break again (a re-sync)
-- starts its wait again.
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local id = text:match("^cage (%S+)$")
    if not id then return end
    local p = G.cage_pending[id] or {}
    p.t = os.clock()
    G.cage_pending[id], G.cage_friend[id] = p, true
end

-- Item-use slots (2026-11-29, playtest + bots A / B). The crest gate (sm80_075_TempleGate_00_3KeyLock) has three
-- slots, CheckTemplateGate_ItemPos{A,B,C}, each with an "ItemUseCheck" object (app.ItemUseCheckParam): its tree goes
-- InteractCheck -> ... -> RemoveItem (the crest out of the inventory) -> Success when a crest is used there, and the
-- crest's picture (sm90_016/017/018_TempleRelief{A,B,C}_00_Set, the slot's PropsProgressSetParam target) shows while
-- its props progress is 1. With all three on Success the gate's own flow opens it: TemplateGate_MainFlow -> AllOff,
-- its Gimmick child GimmickStart -> Wait -> MessageDisplay -> GimmickEnd, motion state Open -> Open_PE, colliders 0
-- off (the shut gate's blocker) and 3, 4 on. Only the gate's motion state used to be shared: the friend's "Open"
-- played the clip here and nothing else - no crests, the blocker still on (playtest: the owner couldn't pass; bot
-- walk test: blocked at the gate). Now the slots and the pictures' progress are shared, and the gate opens here by its
-- own flow (bot walk test: through). Forward only: a slot only goes to Success, a progress only goes up (an older save
-- loaded on one side never takes a crest out of the other).
--   useslot <slot id>      a slot reached Success there; here RemoveItem (this game's copy of the shared key item
--                          goes too; the tree goes on to Success) or Success
--   prog <prop id> <n>     a slot's progress target (the crest's picture) has progress n there
-- ids: "<set model>@<its x,y,z>/<object>" - the slot's parent (CheckTemplateGate_ItemPosB) or the picture, under the
-- first set model above it (the gate). The slots and pictures sit on the gate's doors and move when it opens (bot A:
-- relief B 1.8,-33.3,82.4 -> 1.4,-33.4,82.2), so with their own positions in it the id changed mid-game: a moved
-- picture looked like a new one (sent back to the friend), and a re-sync from an opened gate never matched a shut one.
local SLOT_PENDING_FOR = math.huge      -- (a key item is gone from every bag: never forgotten but with its world, coop8_world_forget)
G.slot_state, G.prog_state = G.slot_state or {}, G.prog_state or {}
G.slot_pending, G.prog_pending, G.slot_applying = G.slot_pending or {}, G.prog_pending or {}, {}
G.slotend_pending = G.slotend_pending or {}
G.slot_used, G.slot_fin = G.slot_used or {}, G.slot_fin or {}      -- id -> when our player last used it; its last end told or set here
G.slot_part = G.slot_part or {}      -- id -> the tree that end needs too (the molding machine's)
G.slot_event = G.slot_event or {}         -- id -> true: the slots seen whose use is an event with the player
G.slot_dup_logged = G.slot_dup_logged or {}
local function anchored_id(go)
    local up = go:call("get_Transform")
    for _ = 1, 4 do
        up = up and up:call("get_Parent")
        local ag = up and up:call("get_GameObject")
        local an = ag and ag:call("get_Name")
        if an and an:match("^sm%d+_") then
            local p = up:call("get_Position")
            return string.format("%s@%.1f,%.1f,%.1f/%s", an:gsub("%s", "_"), p.x, p.y, p.z, (go:call("get_Name"):gsub("%s", "_")))
        end
    end
    return nil
end
-- Slots whose use is an event with the player (2026-12-21, owner: "for the gate you use bolt cutters on my friend
-- didn't see the bolt cutters when I opened the gate and then after it still showed the chain on the gate when I cut
-- it but he could still open it"). The village's cutter gate (sm81_154_FenceGate_00_DoubleDoor_CutOpen) has its slot
-- straight under the gate (Fsm_KeyUse: InteractCheck -> Success -> End), so it had no id and nothing was sent; the
-- doors came unlocked through their own states. Its Success plays the cut with the player in it (bots: the user's
-- player taken to -14.9,160.8, 270 frames), and End hides the chain. A friend's game set to Success would have its
-- own player taken to the gate from wherever it stood, so such a slot (one with app.InteractEventSetParam) is never
-- "used" there: the friend is told when ours ends, and sets theirs to End (bot B: the chain gone at once).
-- The cut itself shows there through the chain, a door leaf (G.leaf) whose motion state is shared, and the user's
-- body (wjack). The cutters don't: sm90_056_ChainCutter_00_Set has no clips of its own, the event's controller
-- plays them on it, and the gate's event started there without its player part crashed the game (bot B: startInteract
-- with the PlayerControl object off, "Invoke threw an exception", gone within 15 s).
--   slotend <id>    a slot with an event came to End there
--   coop8_gimmicks_slot_decide(event, was, node, applied_here, settled)   "use" / "hold" / "end" / nil
--   coop8_gimmicks_slot_id(anchored, parent_name, x, y, z, slot_name)     the slot's id, or nil
-- (2026-12-23, bots, every slot of the story) Looked at twice a second, a slot goes through Success to End between two looks: the
-- castle's four mask statues and the fuse of Beneviento's lift, used by one player, were never told, and the item was gone from both
-- bags: the lift had no fuse in the other game, for good. And many slots end elsewhere: a tree names its ends itself, for the save
-- (app.PropsSaveStateMarkerAction: a film's EndState, a switch board's SpawnedItem, a music box's SpringOn, then End), states the game
-- itself goes straight to when it loads a save. So where our own player's use ended is told, and set there. It is read from what the
-- game would save of the slot now, not only from where its tree is (a music box wound up is in its puzzle, its save says SpringOn).
--   slotend <id> [state]    (no state: End, as before 2026-12-23)
--   coop8_gimmicks_slot_fin(node, marks)       is it an end (marks: the states its tree names for the save)
--   coop8_gimmicks_slot_ended(event, node, saved, marks, told, free)    the end to tell now, or nil (told: the last end told or set
--       here. A slot with an event: once its tree is there, its save says so as the event begins)
--   coop8_gimmicks_slot_onto(ours, theirs, marks)    does theirs go onto ours: forward only (ours: what our save says, or our node). One
--       middle state goes onto another (each is told as it comes: a windmill stopped, its crank taken back), and nothing back from the end
--   coop8_gimmicks_slot_free_id(name, x, y, z)     a slot under no set model, or one itself: its own name and place
-- free: such a slot; no word at Success, only where it ends.
function coop8_gimmicks_slot_decide(event, was, node, applied_here, settled, free)
    if applied_here or settled ~= true or was == nil or was == "Init" or was == node then return nil end
    if node == "Success" and not free then return event and "hold" or "use" end
    if event and node == "End" then return "end" end
    return nil
end
function coop8_gimmicks_slot_ended(event, node, saved, marks, told, free)
    local e = nil
    if not event and coop8_gimmicks_slot_fin(saved, marks) then e = saved
    elseif coop8_gimmicks_slot_fin(node, marks) then e = node end
    if e == nil or e == told or not free and (e == "Success" or told == "Success") then return nil end
    return e
end
-- A slot used more than once (the factory's molding machine: a mold in it, then empty again): back at rest, its last end is forgotten, so
-- the next use is told, and a re-sync doesn't put it back.
--   coop8_gimmicks_slot_again(node, saved, marks, told)
function coop8_gimmicks_slot_again(node, saved, marks, told)
    if told == nil or told == "Success" then return false end
    return not coop8_gimmicks_slot_fin(node, marks) and not coop8_gimmicks_slot_fin(saved, marks)
end
-- The molding machine (sm80_060) waits at MoldCreateWait until the part it made is taken, and the part comes from one of four trees beside
-- it, one for each mold. Set to wait in the friend's game without that tree, their machine waited for a part that never came, for good
-- (bots, 2026-12-23). So the word names the tree, "slotend <id> MoldCreateWait+Fsm_ItemGet_00": both machines make the part, and taking
-- it in one game takes it out of the other's (coop8_items.lua's ipick), which frees both.
--   coop8_gimmicks_slot_part(state)      -> state, tree name (nil: none)
--   coop8_gimmicks_slot_mold(state, nodes)      the tree at work (nodes: name -> its node), nil: none; false: this state needs none
local MOLDS = { "Fsm_ItemGet_00", "Fsm_ItemGet_01", "Fsm_ItemGet_02", "Fsm_ItemGet_03" }
local MOLD_BUSY = { SetMold = true, ItemSpawn = true, OpenMold = true, ItemGetCheck = true }
function coop8_gimmicks_slot_part(state)
    local a, b = tostring(state):match("^([^+]+)%+(.+)$")
    return a or state, b
end
function coop8_gimmicks_slot_mold(state, nodes)
    if state ~= "MoldCreateWait" then return false end
    for _, n in ipairs(MOLDS) do if MOLD_BUSY[nodes[n]] then return n end end
    return nil
end
function coop8_gimmicks_slot_fin(node, marks)
    if not (node and marks and marks[node]) then return false end
    return not (node == "InteractCheck" or node == "None" or node == "Deactive" or node:find("^Init") or node:find("^Past") or node:find("InteractStart$") or node:find("Off$"))
end
local function slot_rank(state, marks)
    if marks.End and state ~= "End" and state:find("End") and marks[state] then return 3 end      -- (a windmill's ZiplineEnd, a landing's EndBoat)
    return SLOT_OVER[state] and 2 or coop8_gimmicks_slot_fin(state, marks) and 1 or 0
end
function coop8_gimmicks_slot_onto(ours, theirs, marks)
    return ours ~= theirs and (slot_rank(theirs, marks) > slot_rank(ours, marks) or slot_rank(theirs, marks) == 1 and slot_rank(ours, marks) == 1)
end
-- An item slot of the ordinary kind? Not the altar in Rose's castle, nor the masks on it: coop8_rose.lua tells its state (bots
-- 2026-12-24: told as a slot too, it was "opened" for the friend past the step that switches its three slots on, and they stayed shut)
function coop8_gimmicks_is_slot(name)
    name = tostring(name)
    return not name:find("^Ch10_PurificationShardCase") and not (name:find("^sm%d+_") ~= nil and not coop8_gimmicks_shared_name(name))
end
function coop8_gimmicks_slot_free_id(name, x, y, z)
    name = tostring(name)
    if name:match("c%d+e%d+") or not coop8_gimmicks_is_slot(name) then return nil end
    return string.format("%s@%.1f,%.1f,%.1f/-", name:gsub("%s", "_"), x, y, z)
end
function coop8_gimmicks_slot_id(anchored, parent_name, x, y, z, slot_name)
    if anchored then return anchored end
    if type(parent_name) ~= "string" or not parent_name:match("^sm%d+_") or parent_name:match("c%d+e%d+") then return nil end
    return string.format("%s@%.1f,%.1f,%.1f/%s", parent_name:gsub("%s", "_"), x, y, z, (tostring(slot_name):gsub("%s", "_")))
end
-- every item-use slot: id -> { bt, node, event, free, info, x, y, z }; and their progress targets: id -> { pc, prog }
local slot_infos = {}              -- id -> { marks, hashes, opens, scenes, starts }: what its tree names for the save (and by their hashes),
-- the nodes that open the bag, those with our own player in a scene, those that wait for a press, and
-- whether it starts a scene with the player itself (app.InteractStart: the wells' crank. 2026-12-23, bots: used by one player, both
-- were taken to the well, the friend from wherever they stood): an event slot too, see coop8_gimmicks_slot_decide
local function slot_info(id, bt)
    local t = slot_infos[id]
    if t then return t end
    t = { marks = {}, hashes = {}, opens = {}, scenes = {}, rests = {} }
    local calc = sdk.find_type_definition("via.murmur_hash"):get_method("calc32(System.String)")
    local ok = pcall(function()
        for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            local scene, rest = false, false
            for _, a in ipairs(nd:get_actions() or {}) do
                local tn = a:get_type_definition():get_full_name()
                scene, rest = scene or SCENES[tn:sub(5)] == true, rest or tn == "app.InteractCheck"
                if tn == "app.PropsSaveStateMarkerAction" then
                    local n = tostring(a:get_field("EndStateName"))
                    if not tostring(nd:get_name()):find("^Init") then t.marks[n] = true end      -- (what Init names is where it starts)
                    if calc then t.hashes[calc:call(nil, n)] = n end
                elseif tn:find("^app%.ItemUseCheck") then t.opens[tostring(nd:get_name())] = true
                elseif tn == "app.InteractStart" then t.starts = true end
            end
            if rest then t.rests[tostring(nd:get_name())] = true elseif scene then t.scenes[tostring(nd:get_name())] = true end
        end
    end)
    if ok then slot_infos[id] = t end
    return t
end
local function slots_now()
    local slots, progs = {}, {}
    for _, p in ipairs(find_all("app.ItemUseCheckParam") or {}) do
        pcall(function()
            local go = p:call("get_GameObject")
            local tr = go:call("get_Transform")
            local name, at, parent = go:call("get_Name"), tr:call("get_Position"), tr:call("get_Parent")
            if not coop8_gimmicks_is_slot(name) then return end
            local id, free = nil, false
            if parent then
                local pgo = parent:call("get_GameObject")
                id = anchored_id(pgo)
                if not id then
                    local pp = parent:call("get_Position")
                    id = coop8_gimmicks_slot_id(nil, pgo:call("get_Name"), pp.x, pp.y, pp.z, name)
                end
            end
            if not id then id, free = coop8_gimmicks_slot_free_id(name, at.x, at.y, at.z), true end
            if not id then return end
            local bt = logic_tree(go)
            if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return end
            -- two slots whose parents share a name under one set model get the same id: the last one read wins.
            -- Logged once per id (review M15, 2026-11-29); the ids stay as they are (both games make the same ones)
            if slots[id] and not G.slot_dup_logged[id] then
                G.slot_dup_logged[id] = true
                log("two item slots share the id " .. id .. ": only one of them is shared")
            end
            slots[id] = { id = id, live = go:call("get_Update"), bt = bt, node = safe(bt.call, bt, "getCurrentNodeName", 0), free = free, info = slot_info(id, bt), go = go, x = at.x, y = at.y, z = at.z,
                event = slot_info(id, bt).starts or go:call("getComponent(System.Type)", sdk.typeof("app.InteractEventSetParam")) ~= nil }
            local pp = go:call("getComponent(System.Type)", sdk.typeof("app.PropsProgressSetParam"))
            local list = pp and safe(pp.get_field, pp, "PropsProgressSetObjectList")
            for i = 0, (list and safe(list.call, list, "get_Count") or 0) - 1 do
                local u = safe(list.call, list, "get_Item", i)
                local tg = u and safe(u.get_field, u, "PropsGimmickProgressGameObject")
                local pc = tg and safe(tg.call, tg, "getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
                local st = pc and safe(pc.call, pc, "get_status")
                local tid = st and anchored_id(tg)
                if tid then progs[tid] = { pc = pc, prog = safe(st.get_field, st, "GimmickProgress") } end
            end
        end)
    end
    return slots, progs
end
-- the state the game would save of this slot now, by name (nil: none, or not one of its tree's)
local function slot_saved(s)
    local c = safe(s.go.call, s.go, "getComponent(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave"))
    return c and safe(function()
        local l = c:call("GetSaveSection"):get_field("TreeInfo")
        return l:call("get_Count") > 0 and s.info.hashes[l:call("get_Item", 0):get_field("StateNameHash")] or nil
    end) or nil
end
local function mold_tree(name)
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local go = sc and safe(sc.call, sc, "findGameObject(System.String)", name)
    local bt = go and logic_tree(go)
    if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return nil end
    return bt, safe(bt.call, bt, "getCurrentNodeName", 0)
end
local function mold_at_work(state)
    local nodes = {}
    if state == "MoldCreateWait" then for _, n in ipairs(MOLDS) do nodes[n] = select(2, mold_tree(n)) end end
    return coop8_gimmicks_slot_mold(state, nodes)
end
local function slot_word(id, state)
    local part = G.slot_part[id]
    return "slotend " .. id .. (state ~= "End" and " " .. state .. (part and "+" .. part or "") or "")
end
local function end_slot(id, s, why, state)
    local part = nil
    state, part = coop8_gimmicks_slot_part(state or "End")
    if s.node == "Success" and not s.free then return true end          -- (ours is in its own event, or going there by itself)
    if safe(s.bt.call, s.bt, "hasNode(System.String)", state) ~= true then return true end
    local saved = slot_saved(s)
    local ours = coop8_gimmicks_slot_fin(saved, s.info.marks) and saved or s.node
    if ours == state then                -- (there already: known for a re-sync, and for the save)
        G.slot_fin[id] = state
        if saved ~= state then mark_saved(s.bt, id, state, s.info.marks) end
        return true
    end
    if not coop8_gimmicks_slot_onto(ours, state, s.info.marks) then return true end
    local mold = nil
    if state == "MoldCreateWait" then
        local at = nil
        if part then mold, at = mold_tree(part) end
        if not mold or at ~= "Before_MakeItem" then return true end      -- (none here, or that part was made here already)
        G.applying[id:sub(1, -3)] = { state = "-", t = os.clock() }      -- (both machines move by themselves: not sent back)
    end
    G.slot_applying[id] = os.clock()
    G.slot_part[id] = part
    local ok = pcall(s.bt.call, s.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", state, 0, nil)
    G.slot_fin[id] = state
    if ok then mark_saved(s.bt, id, state, s.info.marks) end
    if ok and mold then pcall(mold.call, mold, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "SetMold", 0, nil) end
    log(string.format("item slot %s: ended here too (%s): %s -> %s, ok=%s", id, why, tostring(s.node), state, tostring(ok)))
    return ok
end
local function use_slot(id, s, why)
    if s.node == "Success" then return true end
    if s.info.starts then return end_slot(id, s, why) end      -- (a friend's older version says only this of a well)
    if s.event then return true end          -- (never from a friend's word: its Success has our own player)
    G.slot_applying[id] = os.clock()
    G.slot_fin[id] = "Success"
    local node = safe(s.bt.call, s.bt, "hasNode(System.String)", "RemoveItem") and "RemoveItem" or "Success"
    local ok = pcall(s.bt.call, s.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", node, 0, nil)
    log(string.format("item slot %s: used here too (%s): %s -> %s, ok=%s", id, why, tostring(s.node), node, tostring(ok)))
    return ok
end
-- was it our own player: its bag open for this slot (seen at it), or its press within SLOT_NEAR m in the last SLOT_USED_FOR s; and for as
-- long as it is half done (a long film puzzle)
local SLOT_NEAR, SLOT_USED_FOR = 3, 180
local function slot_mine(id, now) return G.slot_used[id] ~= nil and now - G.slot_used[id] < SLOT_USED_FOR end
local function slot_used(id, s, now)
    if s.info.opens[s.node or ""] then G.slot_used[id] = now end
    local p, told = G.last_press, G.slot_fin[id]
    if p and now - p.t < SLOT_USED_FOR and (p.x - s.x) ^ 2 + (p.y - s.y) ^ 2 + (p.z - s.z) ^ 2 < SLOT_NEAR ^ 2 then G.slot_used[id] = now end
    if G.slot_used[id] and told and told ~= "Success" and not SLOT_OVER[told] then G.slot_used[id] = now end
    return slot_mine(id, now)
end
local function set_prog(tid, t, n, why)
    if (t.prog or 0) >= n then return true end
    G.slot_applying[tid] = os.clock()
    local order = safe(t.pc.call, t.pc, "get_order")
    local ok = order ~= nil and pcall(order.call, order, "PropsSetProgressGimmick", n)
    log(string.format("progress %s: %s -> %d here too (%s), ok=%s", tid, tostring(t.prog), n, why, tostring(ok)))
    return ok
end
-- The friend's slot and picture changes wait for a safe moment here (review 2026-11-29): the slot's tree takes the
-- item out of the inventory, and inventory changes during a load or a scene crashed the game twice (coop8_items.lua
-- queues its own for the same reason). Safe = settled, no cutscene, and the slot's tree past Init.
-- And not while our own player is in the slot's scene or puzzle, or picks an item for it (two players at Beneviento's corpse: such a
-- scene is no cutscene, coop8_event_running says no): cut short, the player could stay in it. Nor while our story hasn't switched that
-- part of the world on: its tree takes nothing then, and the word would be lost.
--   coop8_gimmicks_slot_busy(node, info, bag_open, mine)      mine: our player used it lately
--   coop8_gimmicks_slot_there(node, info, live)               its tree can take the word (Init: not set up yet, unless it waits there)
function coop8_gimmicks_slot_busy(node, info, bag_open, mine)
    if info.opens[node] then return bag_open == true end
    if info.scenes[node] then return true end
    return mine == true and not (info.rests[node] or info.marks[node] or node:find("Off$") ~= nil)
end
function coop8_gimmicks_slot_there(node, info, live)
    if live == false or node == nil or node == "" then return false end
    return node ~= "Init" or info.rests.Init == true
end
local function slot_ready(now, s)
    if s then
        if not coop8_gimmicks_slot_there(s.node, s.info, s.live) then return false end
        local gm = s.info.opens[s.node] and sdk.get_managed_singleton("app.GUIManager")
        if coop8_gimmicks_slot_busy(s.node, s.info, gm and safe(gm.call, gm, "isExclusiveMode") == true, slot_mine(s.id, now)) then return false end
    end
    if coop8_settled and not coop8_settled(now) then return false end
    return not (coop8_event_running and coop8_event_running(now))
end
local slot_t = 0
local function poll_slots(now)
    if now - slot_t < 0.5 then return false end
    slot_t = now
    local settled = coop8_settled == nil or coop8_settled(now) == true      -- (coop8_story.lua: loaded and steady)
    local slots, progs = slots_now()
    for id, s in pairs(slots) do
        local was = G.slot_state[id]
        G.slot_state[id] = s.node
        G.slot_event[id] = s.event or nil
        local applied = G.slot_applying[id] ~= nil and now - G.slot_applying[id] < 10
        local d = coop8_send_event and coop8_gimmicks_slot_decide(s.event, was, s.node, applied, settled, s.free)
        local ends = nil
        if G.slot_fin[id] and not applied and coop8_gimmicks_slot_again(s.node, slot_saved(s), s.info.marks, G.slot_fin[id]) then G.slot_fin[id], G.slot_part[id] = nil, nil end
        if coop8_send_event and settled and was ~= nil and slot_used(id, s, now) then
            ends = coop8_gimmicks_slot_ended(s.event, s.node, not s.event and slot_saved(s) or nil, s.info.marks, G.slot_fin[id], s.free)
        end
        if ends then
            local m = mold_at_work(ends)
            if m == nil then ends = nil elseif m then G.slot_part[id] = m end      -- (its part's tree starts a moment later: told then)
        end
        if d == "end" and G.slot_fin[id] == s.node then d = nil end
        if ends and d ~= "use" and d ~= "hold" then d = "end" end
        if d == "use" then
            coop8_send_event("useslot " .. id)
            G.slot_fin[id] = "Success"
            log("item slot " .. id .. ": used here, told the friend")
        elseif d == "hold" then
            log("item slot " .. id .. ": used here, its event has our player: the friend is told when it ends")
        elseif d == "end" then
            ends = ends or s.node
            coop8_send_event(slot_word(id, ends))
            G.slot_fin[id] = ends
            log("item slot " .. id .. ": ended here (" .. ends .. "), told the friend")
        end
        local p = G.slot_pending[id]
        if p and (now - p > SLOT_PENDING_FOR or (slot_ready(now, s) and use_slot(id, s, "friend's, waited for it"))) then G.slot_pending[id] = nil end
        p = G.slotend_pending[id]
        if type(p) == "number" then p = { t = p } end                      -- (kept over a reload from before it had a state)
        if p and (now - p.t > SLOT_PENDING_FOR or (slot_ready(now, s) and end_slot(id, s, "friend's, waited for it", p.state))) then G.slotend_pending[id] = nil end
    end
    for tid, t in pairs(progs) do
        local was = G.prog_state[tid]
        G.prog_state[tid] = t.prog
        local mine = not (G.slot_applying[tid] and now - G.slot_applying[tid] < 10)
        if t.prog and was and t.prog > was and mine and settled and coop8_send_event then
            coop8_send_event(string.format("prog %s %d", tid, t.prog))
            log(string.format("progress %s: %d here, told the friend", tid, t.prog))
        end
        local p = G.prog_pending[tid]
        if p and (now - p.t > SLOT_PENDING_FOR or (slot_ready(now, nil) and set_prog(tid, t, p.n, "friend's, waited for it"))) then G.prog_pending[tid] = nil end
    end
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local out = {}
    local slots, progs = slots_now()
    for id, s in pairs(slots) do
        if s.node == "Success" and not s.event then out[#out + 1] = "useslot " .. id end
        if s.node == "End" and (s.event or G.slot_fin[id]) then out[#out + 1] = "slotend " .. id end
    end
    for id, node in pairs(G.slot_fin) do          -- (ended this session, by either: loaded here now or not)
        if node ~= "Success" and not (slots[id] and slots[id].node == "End") and not (node == "End" and G.slot_event[id]) then
            out[#out + 1] = slot_word(id, node)
        end
    end
    for tid, t in pairs(progs) do if (t.prog or 0) > 0 then out[#out + 1] = string.format("prog %s %d", tid, t.prog) end end
    -- and the ones seen placed earlier this session where they aren't loaded now (review 2026-11-29: the friend
    -- reloaded at the crest gate while this game had moved on, nothing came back, and the gate stayed shut there)
    for id, node in pairs(G.slot_state) do
        if node == "Success" and not slots[id] and not G.slot_event[id] then out[#out + 1] = "useslot " .. id end
        if node == "End" and not slots[id] and G.slot_event[id] then out[#out + 1] = "slotend " .. id end
    end
    for tid, n in pairs(G.prog_state) do
        if not progs[tid] and (tonumber(n) or 0) > 0 then out[#out + 1] = string.format("prog %s %d", tid, tonumber(n)) end
    end
    return out
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_gimmicks_gen ~= GEN then return end
    local now = os.clock()
    local sid = text:match("^useslot (%S+)$")
    if sid then
        local s = (slots_now())[sid]
        if not (s and slot_ready(now, s) and use_slot(sid, s, "friend's")) then G.slot_pending[sid] = now end
        return
    end
    local eid, ends = text:match("^slotend (%S+) ?(%S*)$")
    if eid then
        if ends == "" then ends = nil end
        local s = (slots_now())[eid]
        if not (s and slot_ready(now, s) and end_slot(eid, s, "friend's", ends)) then G.slotend_pending[eid] = { t = now, state = ends } end
        return
    end
    local tid, n = text:match("^prog (%S+) (%d+)$")
    if tid then
        n = tonumber(n)
        local _, progs = slots_now()
        local t = progs[tid]
        if not (t and slot_ready(now, nil) and set_prog(tid, t, n, "friend's")) then
            local p = G.prog_pending[tid]                                      -- (a friend further back never takes a waiting one down)
            G.prog_pending[tid] = { t = now, n = math.max(n, p and p.n or 0), from = p and p.n > n and p.from or from or 1 }
        end
    end
end

-- Key doors (playtest 2026-12-19: the castle's ring door, sm81_083_JewelryDoor_00_DoorItemKeyLock_KeyLock: the friend
-- used the key and went through; here the door unlocked - coop8_world's SetInnerLock - and opened with theirs, but once
-- it shut it couldn't be used, and the key was gone from both bags). A key door's set model has its own tree, its main
-- switch: Off while locked, End once its key was used (the record the save keeps: StateNameHash of "End"). Off keeps
-- both of the door's press points (InteractFront / InteractBehind, pressable while drawn) off; the unlock alone left
-- it Off here. Bot B, castle: End drew the press point again, the key part (ItemKeyLock) ends by itself once unlocked.
-- Shared forward only, like the item slots: a switch only goes to End, and the door is unlocked with it.
--   keydoor <id>    the key door's switch reached End there (id: "<set model>@<x,y,z>")
-- Key doors: a set model with app.DoorBehavior and a child with app.DoorLockCheckParam (its ItemKeyLock).
G.kd_state, G.kd_pending, G.kd_applying = G.kd_state or {}, G.kd_pending or {}, G.kd_applying or {}
local KD_PENDING_FOR = math.huge      -- (a key item is gone from every bag: never forgotten but with its world, coop8_world_forget)
function coop8_gimmicks_keydoor_send(was, now_state, applied_here, settled)
    return was ~= nil and was ~= "End" and now_state == "End" and not applied_here and settled == true
end
local function keydoors_now()
    local out = {}
    for _, p in ipairs(find_all("app.DoorLockCheckParam") or {}) do
        pcall(function()
            local tr = p:call("get_GameObject"):call("get_Transform")
            for _ = 1, 3 do
                tr = tr:call("get_Parent")
                if not tr then return end
                local go = tr:call("get_GameObject")
                local name = go:call("get_Name")
                if name:match("^sm%d+_") and go:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior")) then
                    local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                    if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return end
                    if safe(bt.call, bt, "hasNode(System.String)", "End") ~= true then return end
                    local pos = tr:call("get_Position")
                    local id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), pos.x, pos.y, pos.z)
                    out[id] = { bt = bt, node = tostring(safe(bt.call, bt, "getCurrentNodeName", 0)),
                        door = go:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior")), live = go:call("get_Update") }
                    return
                end
            end
        end)
    end
    return out
end
local function end_keydoor(id, k, why)
    if k.node == "End" then mark_saved(k.bt, id, "End") return true end
    -- (our story hasn't put this door in place yet: its tree takes nothing, so the word waits; bots 2026-12-23)
    if k.live == false then return false end
    G.kd_applying[id] = os.clock()
    if safe(k.door.call, k.door, "IsLocked") == true then pcall(k.door.call, k.door, "SetInnerLock", false, false, false) end
    local ok = pcall(k.bt.call, k.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "End", 0, nil)
    if ok then mark_saved(k.bt, id, "End") end
    log(string.format("key door %s: used here too (%s): %s -> End, ok=%s", id, why, k.node, tostring(ok)))
    return ok
end
local kd_t = 0
local function poll_keydoors(now)
    if now - kd_t < 0.5 then return false end
    kd_t = now
    local settled = coop8_settled == nil or coop8_settled(now) == true
    for id, k in pairs(keydoors_now()) do
        local was = G.kd_state[id]
        G.kd_state[id] = k.node
        local applied = G.kd_applying[id] and now - G.kd_applying[id] < 10
        if coop8_gimmicks_keydoor_send(was, k.node, applied, settled) and coop8_send_event then
            coop8_send_event("keydoor " .. id)
            log("key door " .. id .. ": used here, told the friend")
        end
        local p = G.kd_pending[id]
        if p and (now - p > KD_PENDING_FOR or (slot_ready(now, nil) and end_keydoor(id, k, "friend's, waited for it"))) then G.kd_pending[id] = nil end
    end
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local out, seen = {}, {}
    for id, k in pairs(keydoors_now()) do
        seen[id] = true
        if k.node == "End" then out[#out + 1] = "keydoor " .. id end
    end
    for id, node in pairs(G.kd_state) do if node == "End" and not seen[id] then out[#out + 1] = "keydoor " .. id end end
    return out
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local id = text:match("^keydoor (%S+)$")
    if not id then return end
    local now = os.clock()
    local k = keydoors_now()[id]
    if not (k and slot_ready(now, nil) and end_keydoor(id, k, "friend's")) then G.kd_pending[id] = now end
end

-- Prop successes (playtest 2026-12-19, the castle cellar's lantern puzzle: "it didn't show the fire when the other
-- person lit it"). A lit fire point (sm80_196_FirePoint_00_Ignition2) is its PropsConfigure status GimmickSuccess
-- going 0 -> 1, with no tree to share: only the world check carried it, 10+ s later and never while a player stood
-- near. Now each game sends its own props' successes as they happen and takes the friend's with the game's own
-- PropsOrder.PropsSuccessGimmickSet (the world check's fix), forward only. Crates are left to their own way ("crate").
-- (bot B, castle: 75 PropsConfigure, 2 ms to read them all: looked at once a second)
-- Its Broken (a window shot in the fight there didn't break here, same playtest; the castle's windows are such props,
-- sm83_274_DomiWindow_00_Break) goes the same way, with the game's PropsOrder.PropsBreakSet (the world check's fix).
--   gsuccess <id>      a prop's success there (id: "<set model>@<x,y,z>")
--   gbroken <id>       a prop broken there
--   gshelf <id> <1|0> <n>    a shelf pushed / pulled back there (below)
G.gs_state, G.gs_pending, G.gs_applying = G.gs_state or {}, G.gs_pending or {}, G.gs_applying or {}
G.gb_state, G.gb_pending = G.gb_state or {}, G.gb_pending or {}
function coop8_gimmicks_success_send(was, now_ok, applied_here, settled)
    return was == false and now_ok == true and not applied_here and settled == true
end
-- Things that open by a drawer's order (2026-12-23, owner: "when collecting ammo from drawers both players should be able to get their
-- own pick up"): drawers, cupboards, kitchens, wells, toilets, key boxes. Each is a set model with a child "InteractDrawer" (its
-- PropsConfigure's order: app.PropsDrawerOrder), whose app.ItemSpawnMarker brings out what lies inside once it is open there. Only the
-- animation came over: the friend's drawer stood open with nothing in it, until they "opened" it once more (bots). Now open and shut are
-- told, and done in the other game with the game's own RequestPropsDrawerOpenCloseImmediate, a moment after the animation has run.
--   drawer <id> <1|0>  (id: "<set model>@<x,y,z>")
--   coop8_gimmicks_drawer_send(was, is, applied here lately, settled) -> 1 / 0 to send, or nil
--   coop8_gimmicks_drawer_take({ t, open }, now, ours: open / shut / nil not out here) -> "wait" / "apply" / "done"
local DRAWER_AFTER = 0.8         -- s: the friend's opening animation, shown here by its own state
G.dr_state, G.dr_open, G.dr_pending, G.dr_applied = G.dr_state or {}, G.dr_open or {}, G.dr_pending or {}, G.dr_applied or {}
local drawers = {}               -- filled by successes_now: id -> { order, open }
function coop8_gimmicks_drawer_send(was, is, applied, settled)
    if was == nil or was == is or applied or settled ~= true then return nil end
    return is and 1 or 0
end
function coop8_gimmicks_drawer_take(p, now, ours)
    if ours == p.open or now - p.t > 1800 then return "done" end
    return ours ~= nil and now - p.t >= DRAWER_AFTER and "apply" or "wait"
end
local function note_drawer(c, go)
    local tr = go:call("get_Transform"):call("get_Parent")
    local top = tr and tr:call("get_GameObject"):call("get_Name")
    local order = c:call("get_order")
    if not (top and top:find("^sm%d+_") and order and order:get_type_definition():get_name() == "PropsDrawerOrder") then return end
    local p = tr:call("get_Position")
    drawers[string.format("%s@%.1f,%.1f,%.1f", top:gsub("%s", "_"), p.x, p.y, p.z)] = { order = order, open = c:call("get_status"):get_field("GimmickSuccess") == true }
end
-- The lycans' tank in Chris's chapter (sm84_168_Tank_00_Break; bots 2026-12-30): three air strikes break it, the story waits for the count of
-- each (c03_1_Main 510, 530, 560). The count was each game's own: of two players striking in turn, every other strike was lost (five instead
-- of three). It goes over as a slot's progress does (prog <id> <n>; v0.8.4 knows the word and keeps it unused); two
-- that land within the same second still count as one. The third breaks it: by its own damage where all three were struck, else by the count
-- (coop8_gimmicks_tank_done). And a walk-in area on the way
-- there shows the tank (Mycorrhiza_SwitchArea_On at 45,-40,160): a friend still behind it is moved to the fight by the scene, and had no tank.
--   coop8_gimmicks_count_tell(count, known, settled)       ours went up: tell. known: the last one seen, told or taken. Pure.
--   coop8_gimmicks_tank_show(chapter, shown, distance, free)   show it as that area does? free: loaded, no scene. Pure.
local TANK = "sm84_168_Tank_00_Break"
function coop8_gimmicks_count_tell(count, known, settled)
    return settled == true and count ~= nil and known ~= nil and count > known
end
function coop8_gimmicks_tank_show(chapter, shown, distance, free)
    return chapter == "Chapter3_1" and shown == false and free == true and distance ~= nil and distance < 60      -- (hidden again at 83 m, on the way back)
end
function coop8_gimmicks_tank_done(count, broken, free) return free == true and broken ~= true and count ~= nil and count >= 3 end
G.tank_known = G.tank_known or {}
local function tank_poll(id, t, now, settled)
    if coop8_gimmicks_count_tell(t.n, G.tank_known[id], settled) and coop8_send_event then
        coop8_send_event(string.format("prog %s %d", id, t.n))
        log(string.format("%s: strike %d here, told the friend", id, t.n))
    end
    if t.n then G.tank_known[id] = settled and t.n or G.tank_known[id] end
    local p, free = G.prog_pending[id], slot_ready(now, nil)
    if p and free and set_prog(id, { pc = t.c, prog = t.n }, p.n, "friend's") then
        G.tank_known[id], G.prog_pending[id] = math.max(p.n, t.n or 0), nil
    end
    if coop8_gimmicks_tank_done(t.n, t.br, free) then
        local order = safe(t.c.call, t.c, "get_order")
        local ok = order ~= nil and pcall(order.call, order, "PropsBreakSet", true, true, false, false)
        log(string.format("%s: broken by the third strike of us all, ok=%s", id, tostring(ok)))
        return
    end
    local shown = safe(t.go.call, t.go, "get_UpdateSelf")
    if shown ~= false or not free or t.br then return end
    local me = safe(function() return sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position") end)
    local d = me and math.sqrt((me.x - t.x) ^ 2 + (me.y - t.y) ^ 2 + (me.z - t.z) ^ 2)
    if not d or d >= 60 or not coop8_gimmicks_tank_show(coop8_current_chapter and coop8_current_chapter(), shown, d, free) then return end      -- (the chapter is dear to ask)
    for _, c in ipairs(find_all("app.SetDrawActionParam") or {}) do                -- (what grows on it: switched with it)
        pcall(function()
            local go = c:call("get_GameObject")
            if go:call("get_Name") == "sm84_200_Mycorrhiza_Tank" then go:call("set_UpdateSelf", true) go:call("set_DrawSelf", true) end
        end)
    end
    pcall(t.go.call, t.go, "set_UpdateSelf", true)
    pcall(t.go.call, t.go, "set_DrawSelf", true)
    log(string.format("%s: shown here (our player came past the place that shows it, %.0f m)", id, d))
end
-- A shelf's place moves with it, and its id is told by it: broken a step from where it had stood, it was another one, whose breaking was no news
-- (bots 2026-12-30, the reservoir's: a hole in one game, the way still shut in the other). So it keeps the id it was first seen with.
--   coop8_gimmicks_shelf_id(first, known, there, id) -> its id. first: this object's first one; known: the ids we know shelves by; there: the
--       ids of those looked at already; id: by where it is now. Pure.
G.sh_first = G.sh_first or {}
function coop8_gimmicks_shelf_id(first, known, there, id)
    local function same(a)
        local n1, x1, y1, z1 = a:match("^(.-)@(.-),(.-),(.+)$")
        local n2, x2, y2, z2 = id:match("^(.-)@(.-),(.-),(.+)$")
        return n1 ~= nil and n1 == n2 and (x1 - x2) ^ 2 + (y1 - y2) ^ 2 + (z1 - z2) ^ 2 < 9
    end
    if first and same(first) then return first end
    for k in pairs(known) do if not there[k] and same(k) then return k end end
    return id
end
local function successes_now()
    local out = {}
    drawers = {}
    local box = sdk.typeof("app.PropsBreakItemBoxParam")
    for _, c in ipairs(find_all("app.PropsConfigure") or {}) do
        pcall(function()
            local go = c:call("get_GameObject")
            local name = go:call("get_Name")
            if name == "InteractDrawer" then note_drawer(c, go) return end
            if not name:match("^sm%d+_") or name:match("c%d+e%d+") or go:call("getComponent(System.Type)", box) then return end
            local st = c:call("get_status")
            if not st then return end
            local p = go:call("get_Transform"):call("get_Position")
            -- two copies under one name and place (a pooled prop's stale copy, as crates): the lit one counts, so the
            -- pair never reads lit, unlit, lit by the list's order (bots 2026-12-19: the castle's windows read unlit,
            -- then lit, right after a load)
            local id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)
            if name:find("^sm83_219_Shelf") then
                local a = c:get_address()
                id = coop8_gimmicks_shelf_id(G.sh_first[a], G.sh_know, out, id)
                G.sh_first[a] = id
            end
            local ok, br = st:get_field("GimmickSuccess") == true, st:get_field("Broken") == true
            local e = out[id]
            if name == TANK then out[id] = { c = c, ok = ok, br = br, go = go, x = p.x, y = p.y, z = p.z, n = st:get_field("GimmickProgress") }
            elseif not e then out[id] = { c = c, ok = ok, br = br }
            else
                if ok and not e.ok then e.ok, e.c = true, c end
                if br and not e.br then e.br, e.cb = true, c end
            end
        end)
    end
    return out
end
-- A shelf pushed before a door (sm83_219_Shelf_...: the barricade in the first lycan siege): told it had worked, the friend's copy ran the
-- push's own event (InteractEventSet), which took the friend's player along, from anywhere, for two seconds; and pulled back by one of them
-- it stayed "pushed" in the other game, whose player could never push it again (bots 2026-12-30). Its animation comes over by itself (its
-- motion tree). So its logic goes straight to where that leads, once the animation has played. It goes both ways, so "pushed" can't just win
-- as it does for things that stay done: each move has a number, and the newest wins (a link that was down, a room that wasn't loaded).
--   gshelf <id> <1|0> <n>     pushed / pulled back, its n-th move (n 0: as it was found). A push goes over as gsuccess too, for v0.8.4
--   coop8_gimmicks_shelf_node(nodes, at, pushed) -> the state to set, "-" (nothing to do), "wait" (not now), nil (no such shelf). nodes: a
--       state's name -> whether it takes the player; at: ours now. Pure.
--   coop8_gimmicks_shelf_newer(n, pushed, our_n, our_pushed) -> the friend's word is the newer. Pure.
--   coop8_gimmicks_shelf_moved(was, is, the friend's put on ours s ago / nil) -> our player moved it. Pure.
--   coop8_gimmicks_shelf_found(known, is, pressed s ago / nil, loaded s ago) -> the first look: "found" (as it was), "ours" (our player moved it
--       since it loaded), "behind" (as it was before the last move we know of). Pure.
local SHELF_AFTER = 3.0          -- s: the friend's push or pull, shown here by the shelf's own animation; and a shelf just loaded, till it's at rest
local SHELF_OLD = 20.0           -- s after a friend's gshelf their gsuccess for it says nothing new
G.sh_pending, G.sh_applied, G.sh_know, G.sh_state, G.sh_there, G.sh_word = G.sh_pending or {}, G.sh_applied or {}, G.sh_know or {}, G.sh_state or {}, G.sh_there or {}, G.sh_word or {}
local function shelf_name(id) return id:find("^sm83_219_Shelf") ~= nil end
local SHELF_THERE = { [true] = { Event = 1, End = 1, Revert = 1 }, [false] = { HoldSuccessCheck = 1, RevertEvent = 1, RevertEnd = 1 } }
function coop8_gimmicks_shelf_node(nodes, at, pushed)
    if nodes.Event ~= true or nodes.HoldSuccessCheck == nil or nodes.End == nil then return nil end
    if SHELF_THERE[pushed][at] or at == "BreakAfter" or at == "Finish" then return "-" end
    if pushed then return at == "HoldSuccessCheck" and "End" or "wait" end
    if nodes.RevertEnd == nil then return "-" end
    return at == "Revert" and "RevertEnd" or "wait"
end
function coop8_gimmicks_shelf_newer(n, pushed, our_n, our_pushed)
    return n > our_n or n == our_n and pushed == true and our_pushed ~= true
end
function coop8_gimmicks_shelf_moved(was, is, applied_ago)
    return was ~= nil and was ~= is and not (applied_ago and applied_ago < SHELF_AFTER)
end
function coop8_gimmicks_shelf_found(k, is, pressed_ago, there_for)
    if is == (k ~= nil and k.pushed == true) then return "found" end
    if pressed_ago and pressed_ago <= there_for then return "ours" end
    return k and "behind" or "found"
end
local shelf_nodes = {}           -- a set model's name -> its logic tree's states (as above), {} for one that isn't a shelf
local function shelf_tree(c)                          -- its tree, its states; nil, true: no such shelf; nil: not loaded yet
    local go = safe(c.call, c, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    if not name then return nil end
    if shelf_nodes[name] and not next(shelf_nodes[name]) then return nil, true end
    local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if not bt then return nil, shelf_nodes[name] == nil end
    if (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return nil end
    if not shelf_nodes[name] then
        local out = {}
        local ok = pcall(function()
            for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
                local acts = {}
                for _, a in ipairs(nd:get_actions() or {}) do acts[#acts + 1] = a:get_type_definition():get_full_name() end
                out[tostring(nd:get_name())] = coop8_gimmicks_takes_player(acts)
            end
        end)
        if not ok or not next(out) then return nil end                         -- (not told: asked again)
        shelf_nodes[name] = coop8_gimmicks_shelf_node(out, nil, true) and out or {}
        if not next(shelf_nodes[name]) then return nil, true end
    end
    return bt, shelf_nodes[name]
end
local function no_shelf(c)                            -- (known not to be one; a tree still loading isn't that)
    local bt, no = shelf_tree(c)
    return bt == nil and no == true
end
local function shelf_take(id, n, pushed, from)                                -- the friend's word
    local k = G.sh_know[id]
    if k and not coop8_gimmicks_shelf_newer(n, pushed, k.n, k.pushed) then return end
    G.sh_know[id] = { n = n, pushed = pushed }
    G.sh_pending[id] = { t = os.clock(), pushed = pushed, from = from }
end
function coop8_gimmicks_shelf_fix(c, pushed)                                  -- (the world check's: true: it's a shelf, ours to see to)
    if coop8_gimmicks_gen ~= GEN then return false end
    local ok, id = pcall(function()
        local go = c:call("get_GameObject")
        local p = go:call("get_Transform"):call("get_Position")
        return G.sh_first[c:get_address()] or string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), p.x, p.y, p.z)
    end)
    if not ok or not shelf_name(id) or no_shelf(c) then return false end
    shelf_take(id, 0, pushed)
    return true
end
local function shelf_follow(id, s, p, now)                                    -- true: done with it
    local bt, nodes = shelf_tree(s.c)
    if not bt then return false end
    local at = safe(bt.call, bt, "getCurrentNodeName", 0)
    local to = coop8_gimmicks_shelf_node(nodes, at and tostring(at), p.pushed)
    if to == "wait" then return false end
    if to == "-" or not to then return true end
    local order = safe(s.c.call, s.c, "get_order")
    -- (both at once: at its end with the old answer, the shelf would run the event the other way)
    local ok = order ~= nil and pcall(order.call, order, "PropsSuccessGimmickSet", p.pushed)
        and pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", to, 0, nil)
    if ok then
        G.sh_applied[id], G.sh_state[id] = now, p.pushed
        mark_saved(bt, id, p.pushed and "Event" or "RevertEvent")
    end
    log(string.format("shelf %s: %s here too (friend's), %s -> %s, ok=%s", id, p.pushed and "pushed" or "pulled back", tostring(at), to, tostring(ok)))
    return true
end
local function shelf_words(id, k)                                             -- (gshelf first: a friend who knows it lets the other be)
    return "gshelf " .. id .. " " .. (k.pushed and 1 or 0) .. " " .. k.n, k.pushed and "gsuccess " .. id or nil
end
local function shelf_poll(id, s, now, settled)
    local there = G.sh_there[id]
    if not there then                                                         -- (loaded just now: its state isn't its last one yet)
        G.sh_there[id], G.sh_state[id] = now, nil
        return
    end
    if now - there < SHELF_AFTER or not settled then return end
    local k = G.sh_know[id]
    local press = G.sh_press[id]
    local first = G.sh_state[id] == nil and coop8_gimmicks_shelf_found(k, s.ok, press and now - press, now - there)
    if first == "found" or first == "behind" then
        G.sh_state[id] = s.ok
        if not k then k = { n = 0, pushed = s.ok } G.sh_know[id] = k end
        if first == "behind" and not G.sh_pending[id] then G.sh_pending[id] = { t = now - SHELF_AFTER, pushed = k.pushed } end
    elseif first == "ours" or coop8_gimmicks_shelf_moved(G.sh_state[id], s.ok, G.sh_applied[id] and now - G.sh_applied[id]) then
        k = { n = (k and k.n or 0) + 1, pushed = s.ok }
        G.sh_know[id], G.sh_state[id], G.sh_pending[id] = k, s.ok, nil        -- (ours is the newer)
        local a, b = shelf_words(id, k)
        if coop8_send_event then coop8_send_event(a) if b then coop8_send_event(b) end end
        log(string.format("shelf %s: %s here (move %d), told the friend", id, s.ok and "pushed" or "pulled back", k.n))
    elseif not k and G.sh_state[id] == s.ok then
        G.sh_know[id] = { n = 0, pushed = s.ok }
    end
    local p = G.sh_pending[id]
    if p and now - p.t >= SHELF_AFTER and slot_ready(now, nil) and shelf_follow(id, s, p, now) then G.sh_pending[id] = nil end
end
local function set_success(id, s, why)
    if s.ok then return true end
    G.gs_applying[id] = os.clock()
    local order = safe(s.c.call, s.c, "get_order")
    local ok = order ~= nil and pcall(order.call, order, "PropsSuccessGimmickSet", true)
    log(string.format("prop %s: success here too (%s), ok=%s", id, why, tostring(ok)))
    return ok
end
local function set_broken(id, s, why)
    if s.br then return true end
    G.gs_applying[id] = os.clock()
    local order = safe(s.c.call, s.c, "get_order")
    local ok = order ~= nil and pcall(order.call, order, "PropsBreakSet", true, true, false, false)
    log(string.format("prop %s: broken here too (%s), ok=%s", id, why, tostring(ok)))
    return ok
end
local gs_t = 0
local function poll_successes(now)
    if now - gs_t < 1.0 then return false end
    gs_t = now
    local settled = settled_now()
    local all = successes_now()
    for id in pairs(G.sh_there) do if not all[id] then G.sh_there[id] = nil end end
    for id, s in pairs(all) do
        local shelf = shelf_name(id) and not no_shelf(s.c)
        if shelf then shelf_poll(id, s, now, settled)
        elseif G.sh_pending[id] then                                          -- (the name, but no such shelf: like any other prop)
            if G.sh_pending[id].pushed then G.gs_pending[id] = now end
            G.sh_pending[id], G.sh_know[id] = nil, nil
        end
        if s.go then tank_poll(id, s, now, settled) end
        local was = G.gs_state[id]
        if not shelf then G.gs_state[id] = s.ok end
        local applied = G.gs_applying[id] and now - G.gs_applying[id] < 10
        if not shelf and coop8_gimmicks_success_send(was, s.ok, applied, settled) and coop8_send_event then
            coop8_send_event("gsuccess " .. id)
            log("prop " .. id .. ": success here, told the friend")
        end
        local p = G.gs_pending[id]
        if p and not shelf and (now - p > KD_PENDING_FOR or (slot_ready(now, nil) and set_success(id, s, "friend's, waited for it"))) then G.gs_pending[id] = nil end
        local wb = G.gb_state[id]
        G.gb_state[id] = s.br
        if coop8_gimmicks_success_send(wb, s.br, applied, settled) and coop8_send_event then
            coop8_send_event("gbroken " .. id)
            log("prop " .. id .. ": broken here, told the friend")
        end
        local pb = G.gb_pending[id]
        if pb and (now - pb > KD_PENDING_FOR or (slot_ready(now, nil) and set_broken(id, s, "friend's, waited for it"))) then G.gb_pending[id] = nil end
    end
    for id, d in pairs(drawers) do
        local go = coop8_gimmicks_drawer_send(G.dr_state[id], d.open, G.dr_applied[id] and now - G.dr_applied[id] < 3, settled)
        G.dr_state[id], G.dr_open[id] = d.open, d.open or nil
        if go then
            G.dr_pending[id] = nil                       -- (ours is the newer)
            if coop8_send_event then coop8_send_event("drawer " .. id .. " " .. go) end
        end
    end
    for id in pairs(G.dr_state) do if not drawers[id] then G.dr_state[id] = nil end end      -- (its room unloaded: back, it reads shut at first)
    for id, p in pairs(G.dr_pending) do
        local d = drawers[id]
        local what = coop8_gimmicks_drawer_take(p, now, d and d.open)
        if what == "apply" and slot_ready(now, nil) and not (coop8_items_hands_off and coop8_items_hands_off(now)) then      -- (not under an item being looked at)
            local ok = pcall(d.order.call, d.order, "RequestPropsDrawerOpenCloseImmediate", p.open)
            G.dr_applied[id], what = now, "done"
            log(string.format("drawer %s: %s here too (friend's), ok=%s", id, p.open and "open" or "shut", tostring(ok)))
        end
        if what == "done" then G.dr_pending[id] = nil end
    end
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local out, seen = {}, {}
    local function told_pushed(id)                                             -- (a shelf not looked at yet, just loaded: no new push)
        if shelf_name(id) then out[#out + 1] = "gshelf " .. id .. " 1 0" end
        out[#out + 1] = "gsuccess " .. id
    end
    for id, s in pairs(successes_now()) do
        seen[id] = true
        if s.ok and not G.sh_know[id] then told_pushed(id) end
        if s.br then out[#out + 1] = "gbroken " .. id end
    end
    for id, k in pairs(G.sh_know) do
        if k.n > 0 or k.pushed then                                            -- (never moved: nothing to say)
            local a, b = shelf_words(id, k)
            out[#out + 1] = a
            if b then out[#out + 1] = b end
        end
    end
    for id, n in pairs(G.tank_known) do if n > 0 then out[#out + 1] = string.format("prog %s %d", id, n) end end
    for id, ok in pairs(G.gs_state) do if ok == true and not seen[id] and not G.sh_know[id] then told_pushed(id) end end
    for id, br in pairs(G.gb_state) do if br == true and not seen[id] then out[#out + 1] = "gbroken " .. id end end
    for id, d in pairs(drawers) do G.dr_open[id] = d.open or nil end
    for id, open in pairs(G.dr_open) do if open then out[#out + 1] = "drawer " .. id .. " 1" end end
    return out
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_gimmicks_gen ~= GEN then return end
    local dr, open = text:match("^drawer (%S+) ([01])$")
    if dr then G.dr_pending[dr] = { t = os.clock(), open = open == "1" } return end
    local now = os.clock()
    local sh, pushed, nth = text:match("^gshelf (%S+) ([01]) (%d+)$")
    if sh then
        G.sh_word[sh] = now
        shelf_take(sh, tonumber(nth), pushed == "1", from or 1)
        return
    end
    local kind, id = text:match("^g(%l+) (%S+)$")
    if not (id and (kind == "success" or kind == "broken")) then return end
    if kind == "success" and shelf_name(id) then            -- (from v0.8.4: a push of theirs)
        if now - (G.sh_word[id] or -100) > SHELF_OLD then shelf_take(id, (G.sh_know[id] and G.sh_know[id].n or 0) + 1, true, from or 1) end
        return
    end
    local s = successes_now()[id]
    if kind == "success" then
        if not (s and slot_ready(now, nil) and set_success(id, s, "friend's")) then G.gs_pending[id] = now end
    elseif not (s and slot_ready(now, nil) and set_broken(id, s, "friend's")) then G.gb_pending[id] = now end
end

-- The tool of a prop's event (2026-12-21, owner: "for the gate you use bolt cutters on my friend didn't see the bolt
-- cutters when I opened the gate"). The cutters (sm90_056_ChainCutter_00_Set) are a hidden child of the chain
-- (sm80_423_CutChain_00_CutChain) with a mesh, 7 joints and no clips of their own. In the game that cuts, the gate's
-- event moves them onto the chain (local 0,0,0 from their parked 0,0,2) and its controller plays clip 0 of the CHAIN's
-- own list on them (sm80_423.motlist: 0 = sm90_056_Event_Cut_Chain, 10 = sm80_423_Event_Cut_Chain, 11 = the player's),
-- frame for frame with the chain's clip 10, drawn from 0.4 s before the clip to 0.5 s after its end (bots). In the
-- friend's game that event never runs (it would take their own player), so theirs stay parked and hidden.
-- There the mod shows a copy of its own: when a friend's state is put on a prop (set_state), each hidden child with a
-- mesh whose own set-model id names a clip in the prop's list (child id + the state's name after the prop's id) gets a
-- copy - the child's mesh and material by path, a Motion with that list in a DynamicMotionBank of its own (the game's
-- own objects' banks are never touched) - held at the prop's place and on the prop's clip frame until the prop's clip
-- ends, the prop is hidden (the slot's End) or 30 s pass.
--   coop8_gimmicks_tool_clip(prop_name, state, child_name)   the clip's name, or nil
--   coop8_gimmicks_tool_state()                              (tests) the last copy: shown, clip, frame, end, place
local TOOL_BANK = 904
coop8_gimmicks_tool_lists = coop8_gimmicks_tool_lists or {}      -- list holders, kept for good (add_ref_permanent)
if coop8_gimmicks_tools then                                      -- (a script reload: the last load's copies go)
    for _, e in pairs(coop8_gimmicks_tools) do if e.go then pcall(e.go.call, e.go, "destroy", e.go) end end
end
coop8_gimmicks_tools = {}
local TOOLS, TOOL_LAST = coop8_gimmicks_tools, nil
-- (review 2026-12-21) What this script keeps of a world goes with it (coop8_enemies.lua calls this at a load or a new game):
-- a crest the friend had placed was used up in the save loaded after them, and a host back in an older save told its guest
-- that the gate was open.
local KEPT = { mine = { "mine", "lsent", "known", "crate_state", "crate_broken", "cage_state", "cage_broken", "slot_state", "slot_event",
        "slot_used", "slot_fin", "slot_part", "prog_state", "kd_state", "known_ga", "tank_known", "sh_first", "sh_press", "sh_applied", "sh_know", "sh_state", "sh_there", "sh_word", "gs_state", "gb_state", "dr_state", "dr_open" },
    theirs = { "pending", "pending_sync", "crate_pending", "cage_pending", "cage_friend", "slot_pending", "slotend_pending",
        "prog_pending", "kd_pending", "gs_pending", "sh_pending", "gb_pending", "dr_pending" } }
coop8_world_forget = coop8_world_forget or {}
coop8_world_forget.gimmicks = function(whose)
    if coop8_gimmicks_gen ~= GEN then return end
    if whose == "theirs" then for id in pairs(G.sh_pending) do G.sh_know[id] = nil end end      -- (their shelf's move, not on ours yet)
    for _, k in ipairs(KEPT[whose] or {}) do for id in pairs(G[k] or {}) do G[k][id] = nil end end
    if whose == "mine" then for key in pairs(TOOLS) do TOOLS[key] = nil end TOOL_LAST, G.last_press = nil, nil end      -- (their objects go with the load)
end
-- What goes both ways (a shelf) or is counted (the tank) starts afresh with every world of ours, a Restart's too: kept over it, the shelf pushed
-- itself before the door again (its number was still known), and a fresh tank had its strikes (review 2026-12-30). And with a friend's world goes
-- what they said of theirs and isn't on ours yet. (What the friends still have they tell again once we're back.)
coop8_world_gone_listeners = coop8_world_gone_listeners or {}
coop8_world_gone_listeners.gimmicks = function()
    if coop8_gimmicks_gen ~= GEN then return end
    for _, k in ipairs({ "sh_first", "sh_press", "sh_applied", "sh_know", "sh_state", "sh_there", "sh_word", "sh_pending", "tank_known" }) do for id in pairs(G[k]) do G[k][id] = nil end end
    for _, k in ipairs({ "prog_pending", "gb_pending", "gb_state" }) do
        for id in pairs(G[k]) do if id:find(TANK, 1, true) == 1 then G[k][id] = nil end end
    end
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_gimmicks_gen ~= GEN or not text:find("^eworld ") then return end
    for id, p in pairs(G.sh_pending) do if p.from == (from or 1) then G.sh_pending[id], G.sh_know[id] = nil, nil end end
    for id, p in pairs(G.prog_pending) do if p.from == (from or 1) and id:find(TANK, 1, true) == 1 then G.prog_pending[id] = nil end end
end
local TOOL_CHANGE, TOOL_INFO = nil, nil
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then TOOL_CHANGE = m end
end
for _, m in ipairs(sdk.find_type_definition("via.motion.Motion"):get_methods()) do
    if m:get_name() == "getMotionInfoByIndex" and #(m:get_param_types() or {}) == 3 then TOOL_INFO = m end
end
function coop8_gimmicks_tool_clip(prop_name, state, child_name)
    if type(prop_name) ~= "string" or type(state) ~= "string" or type(child_name) ~= "string" then return nil end
    local pid, cid = prop_name:match("^(sm%d+_%d+)_"), child_name:match("^(sm%d+_%d+)_")
    if not pid or not cid or pid == cid then return nil end
    if state:sub(1, #pid + 1) ~= pid .. "_" or #state <= #pid + 1 then return nil end
    return cid .. "_" .. state:sub(#pid + 2)
end
local function tool_motion(go)
    return go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
end
-- the prop's own list: its path as the game resolved it, and the id and length of the clip with that name
local function tool_find(pmo, want)
    if not TOOL_INFO then return nil end
    local L = safe(pmo.call, pmo, "getLayer", 0)
    local bank = L and safe(L.call, L, "get_MotionBankID") or 0
    local path = nil
    for i = 0, (safe(pmo.call, pmo, "getActiveMotionBankCount") or 0) - 1 do
        local b = safe(pmo.call, pmo, "getActiveMotionBank", i)
        local ml = b and safe(b.call, b, "get_MotionList")
        local rp = ml and safe(ml.call, ml, "get_ResourcePath")
        if type(rp) == "string" and rp ~= "" then path = rp break end
    end
    if not path then return nil end
    for i = 0, (safe(pmo.call, pmo, "getMotionCount", bank) or 0) - 1 do
        local info = sdk.create_instance("via.motion.MotionInfo")
        if info then
            info = info:add_ref(); safe(info.call, info, ".ctor")
            if pcall(TOOL_INFO.call, TOOL_INFO, pmo, bank, i, info) and safe(info.call, info, "get_MotionName") == want then
                return safe(info.call, info, "get_MotionID"), path
            end
        end
    end
    return nil
end
local function tool_list(path)
    -- (only the resolved spelling loads, see coop8_ghost.lua put_list)
    if path:sub(1, 4) ~= "_GE/" then path = "_GE/" .. path end
    local h = coop8_gimmicks_tool_lists[path]
    if not h then
        local r = safe(sdk.create_resource, "via.motion.MotionListResource", path)
        if not r then return nil end
        r:add_ref()
        h = safe(r.create_holder, r, "via.motion.MotionListResourceHolder")
        if not h then return nil end
        h:add_ref_permanent()
        coop8_gimmicks_tool_lists[path] = h
    end
    return h, path
end
local function tool_build(child, list_path, made)
    local mesh = safe(child.call, child, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local mh, mt = mesh and safe(mesh.call, mesh, "getMesh"), mesh and safe(mesh.call, mesh, "get_Material")
    local mpath, tpath = mh and safe(mh.call, mh, "get_ResourcePath"), mt and safe(mt.call, mt, "get_ResourcePath")
    local folder = safe(child.call, child, "get_Folder")
    if type(mpath) ~= "string" or type(tpath) ~= "string" or not folder then return nil end
    local h, path = tool_list(list_path)
    if not h then log("a tool's clip list isn't here: " .. tostring(list_path)) return nil end
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local go = create:call(nil, "coop8_tool", folder)
    if not go then return nil end
    go = go:add_ref(); safe(go.call, go, ".ctor")
    made.go = go
    safe(go.call, go, "set_DrawSelf", false)
    local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if not m then pcall(go.call, go, "destroy", go) return nil end
    m = m:add_ref(); safe(m.call, m, ".ctor()")
    local r = sdk.create_resource("via.render.MeshResource", mpath); r:add_ref()
    local rh = r:create_holder("via.render.MeshResourceHolder"); rh:add_ref()
    local mr = sdk.create_resource("via.render.MeshMaterialResource", tpath); mr:add_ref()
    local mrh = mr:create_holder("via.render.MeshMaterialResourceHolder"); mrh:add_ref()
    m:call("setMesh", rh); m:call("set_Material", mrh)
    safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
    local mo = go:call("createComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if not mo then pcall(go.call, go, "destroy", go) return nil end
    mo = mo:add_ref(); safe(mo.call, mo, ".ctor()")
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
    mo:call("setLayerCount", 1); mo:call("setLayer", 0, tl)
    local db = sdk.create_instance("via.motion.DynamicMotionBank")
    if not db then pcall(go.call, go, "destroy", go) return nil end
    db = db:add_ref(); safe(db.call, db, ".ctor")
    safe(db.call, db, "set_MotionList", h)
    safe(db.call, db, "set_OverwriteBankID", true)
    safe(db.call, db, "set_BankID", TOOL_BANK)
    safe(db.call, db, "set_OverwriteBankType", true)
    safe(db.call, db, "set_BankType", 0)
    safe(mo.call, mo, "setDynamicMotionBankCount", 1)
    safe(mo.call, mo, "setDynamicMotionBank", 0, db)
    safe(mo.call, mo, "setupMotionBank")
    log("an event's tool built: " .. tostring(safe(child.call, child, "get_Name")) .. " (" .. mpath .. ", clips from " .. path .. ")")
    return { go = go, mo = mo, db = db, name = safe(child.call, child, "get_Name") }
end
local function tool_hide(e, why)
    if e.go then safe(e.go.call, e.go, "set_DrawSelf", false) end
    if e.active then log("an event's tool hidden again: " .. tostring(e.name) .. " (" .. why .. ")") end
    e.active, e.shown = nil, false
end
function coop8_gimmicks_tool_start(prop, state)
    if not (TOOL_CHANGE and prop) then return end
    local pname, ptr = safe(prop.call, prop, "get_Name"), safe(prop.call, prop, "get_Transform")
    local pmo = tool_motion(prop)
    if not (pname and ptr and pmo) then return end
    local ch = safe(ptr.call, ptr, "get_Child")
    while ch do
        local g = safe(ch.call, ch, "get_GameObject")
        local want = g and coop8_gimmicks_tool_clip(pname, state, safe(g.call, g, "get_Name"))
        if want and safe(g.call, g, "get_DrawSelf") == false then
            local clip, path = tool_find(pmo, want)
            if clip then
                local key = g:get_address()
                local e = TOOLS[key]
                if e and not coop8_alive(e.go) then e, TOOLS[key] = nil, nil end
                if not e then
                    local made = {}
                    local ok, r = pcall(tool_build, g, path, made)
                    if ok then e = r
                    else                                           -- (half built: a hidden object left in the scene for good)
                        log("an event's tool couldn't be built: " .. tostring(r))
                        if made.go then pcall(made.go.call, made.go, "destroy", made.go) end
                    end
                    TOOLS[key] = e
                end
                if e then
                    e.active = { prop = prop, ptr = ptr, pmo = pmo, clip = clip, t = os.clock(), try_t = 0 }
                    TOOL_LAST = e
                    log(string.format("an event's tool: %s plays %s (clip %d) with %s", tostring(e.name), want, clip, pname))
                end
            end
        end
        ch = safe(ch.call, ch, "get_Next")
    end
end
local function tool_tick(now)
    for key, e in pairs(TOOLS) do
        local a = e.active
        if a then
            local here = coop8_alive(e.go) and coop8_alive(a.prop)
            local tr = here and safe(e.go.call, e.go, "get_Transform")
            local L = here and safe(a.pmo.call, a.pmo, "getLayer", 0)
            local pf, pe = L and safe(L.call, L, "get_Frame"), L and safe(L.call, L, "get_EndFrame")
            if not (tr and pf and pe) then
                e.active, e.shown = nil, false
                TOOLS[key] = nil                                   -- (a load took it, or the prop)
            elseif now - a.t > 30 then tool_hide(e, "30 s")
            elseif safe(a.prop.call, a.prop, "get_DrawSelf") == false then tool_hide(e, "the prop is hidden")
            elseif a.playing and pe > 0 and pf >= pe - 0.5 then tool_hide(e, "the prop's clip is over")
            else
                local p, q = safe(a.ptr.call, a.ptr, "get_Position"), safe(a.ptr.call, a.ptr, "get_Rotation")
                if p and q then safe(tr.call, tr, "set_Position", p); safe(tr.call, tr, "set_Rotation", q) end
                local layer = safe(e.mo.call, e.mo, "getLayer", 0)
                if not a.playing then
                    -- on once the copy's bank has the clip (the list loads by itself) and the prop's clip runs
                    if layer and pe > 0 and now >= a.try_t then
                        a.try_t = now + 0.1
                        if safe(e.db.call, e.db, "hasDynamicMotion", TOOL_BANK, a.clip, 0) == true
                            and pcall(TOOL_CHANGE.call, TOOL_CHANGE, layer, TOOL_BANK, a.clip, pf + 0.0, 0.0, 2, 0) then
                            a.playing = true
                        end
                    end
                elseif layer then
                    local f = safe(layer.call, layer, "get_Frame") or 0
                    if math.abs(f - pf) > 3 then safe(layer.call, layer, "set_Frame", pf + 0.0) end
                    safe(layer.call, layer, "set_Speed", 1.0)
                    if not e.shown and (safe(layer.call, layer, "get_EndFrame") or 0) > 0 then
                        safe(e.go.call, e.go, "set_DrawSelf", true)
                        e.shown = true
                    end
                end
            end
        end
    end
end
function coop8_gimmicks_tool_state()
    local e = TOOL_LAST
    if not e then return nil end
    local out = { name = e.name, shown = e.shown == true, active = e.active ~= nil }
    pcall(function()
        local layer = e.mo:call("getLayer", 0)
        out.bank, out.clip, out.frame, out["end"] = layer:call("get_MotionBankID"), layer:call("get_MotionID"), layer:call("get_Frame"), layer:call("get_EndFrame")
        local p = e.go:call("get_Transform"):call("get_Position")
        out.x, out.y, out.z = p.x, p.y, p.z
        out.drawn = e.go:call("get_DrawSelf") == true
    end)
    return out
end
-- The looks take turns, one a frame (2026-11-30, profile: all came due on the same frame twice a second, one hitch of up
-- to 40 ms; 2026-12-23: the four still sharing a turn made 15 ms of it). The slots come just before the props' trees and
-- registers: a gate's own opening follows them, so "useslot" goes out before its motion state's "fsm". One that isn't due
-- (it says false) gives its turn to the next. Pure but for the looks:
--   coop8_gimmicks_turn(looks, at, now, tell) -> the look that had this frame; tell(name, error)
function coop8_gimmicks_turn(looks, at, now, tell)
    for _ = 1, #looks do
        at = at % #looks + 1
        local ok, r = pcall(looks[at][2], now)
        if not ok then tell(looks[at][1], r) end
        if not ok or r ~= false then return at end
    end
    return at
end
local LOOKS = { { "interactables", find_interactables }, { "key door", poll_keydoors }, { "prop success", poll_successes }, { "slot", poll_slots },
    { "props", poll }, { "registers", poll_regs_set }, { "changes", poll_regs }, { "crate", poll_crates }, { "cage", poll_cages },
    { "pickup", function(now) return poll_pickups(now) end } }
local turn = 0
local function look_failed(name, err) log(name .. " poll error: " .. tostring(err)) end
re.on_frame(function()
    if coop8_gimmicks_gen ~= GEN then return end
    do
        local tok, terr = pcall(tool_tick, os.clock())
        if not tok then log("tool tick error: " .. tostring(terr)) end
    end
    if coop8_in_play and not coop8_in_play() then
        tree_cur, reg_seen = nil, nil
        return
    end        -- (a load: nothing read from the world going away)
    turn = coop8_gimmicks_turn(LOOKS, turn, os.clock(), look_failed)
end)
log("loaded (generation " .. GEN .. ")")
