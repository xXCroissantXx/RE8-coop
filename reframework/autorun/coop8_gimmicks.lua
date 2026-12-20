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
-- Each component is looked at once (2026-11-30, owner: "make the game more optimized"; profile: these walks and
-- read_props' cost up to 40 ms at a time, a hitch twice a second). A component in the list read now at an address
-- seen before is the same one; a gone one's address drops out as the lists are read fresh. Every 30 s all are looked
-- at again, in case the game put a new one where an old one was. Nothing is kept while a load runs (half-built props).
-- The kinds take turns, one a look (a search of the whole scene costs up to 1 ms each): each is looked at every 4 s.
local INTER_KINDS = { "app.PropsBreakItemBoxParam", "app.PropsBehaviorTreeSave", "app.InteractNormal", "app.InteractHold" }
local inter_t, inter_i, inter_seen, inter_seen_t = -100, 0, {}, {}
G.crates = G.crates or {}
local function steady_now()           -- in play (the looks keep what they named only then)
    return not coop8_in_play or coop8_in_play()
end
-- settled (coop8_story.lua: in play 6 s, no chapter change for 10 s): the friend's states are applied only then
-- (review 2026-11-30: settled for the caches too re-named every tree for the first 6 s after each load)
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
    if now - inter_t < 0.75 then return end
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
--   coop8_gimmicks_logic_decide(act, state, jacked, x, y, z, now)   the sender: "no" (not ours) / "wait" / "send" /
--       "passage" / "drop" (never came to rest); act = { t, x, y, z, from }: x, y, z where the prop's event first had
--       our player (none: no event had it), from the prop's state at our press (none: seen by the jack alone)
--   coop8_gimmicks_logic_track(act, jacked, x, y, z)  one look at our player during it (where the event had it)
--   coop8_gimmicks_jack_prop(game object)            "<id>#L" of the set model it is under (our jack's controller)
--   coop8_gimmicks_logic_accept(ours, friend's)      the receiver: "apply" / "same" / "refuse" (not at rest) / "busy"
local PASSAGE_M = 1.5           -- m: carried farther by the prop's event = a passage (the faucet: 0.14, bot A)
local LOGIC_ACT_FOR = 60        -- s: our interaction with a prop is forgotten if the prop never comes to rest
G.twin = G.twin or {}           -- id -> true: a prop with both trees (the id is its motion tree's only)
G.lact = G.lact or {}           -- "<id>#L" -> { t, x, y, z, from }: our player's interaction with it (see decide)
G.lsent = G.lsent or {}         -- "<id>#L" -> the rest state we sent (for the re-sync)
function coop8_gimmicks_logic_rest(st)
    st = st ~= nil and tostring(st) or ""
    return st == "End" or st:find("^InteractCheck_.") ~= nil
end
function coop8_gimmicks_logic_decide(act, st, jacked, x, y, z, now)
    if not act then return "no" end
    if now - act.t > LOGIC_ACT_FOR then return "drop" end
    if jacked or not coop8_gimmicks_logic_rest(st) then return "wait" end
    if act.from ~= nil and st == act.from then return "wait" end      -- pressed: the prop hasn't left that state yet
    -- (where the event let our player go, when looks saw it: not where our player has walked since)
    local ex, ey, ez = act.ex or x, act.ey or y, act.ez or z
    if act.x and math.sqrt((ex - act.x) ^ 2 + (ey - act.y) ^ 2 + (ez - act.z) ^ 2) > PASSAGE_M then return "passage" end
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
local function tree_kind(bt, go)
    local tn = safe(function() return bt:get_type_definition():get_full_name() end)
    if tn ~= "via.behaviortree.BehaviorTree" then return "motion" end
    if not safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2")) then return "solo" end
    if (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return "twin_wait" end
    return safe(bt.call, bt, "hasNode(System.String)", "InteractCheck") == true and "twin_ic" or "twin"
end

-- Every prop the story sets or checks right now: id -> { bt, state }. nil when the scene can't be read. Read in two
-- parts (the trees, then the registers: read_trees / read_regs), which poll takes on two frames.
-- The trees' ids by address (2026-11-30, profile: naming every tree each look cost 7-9 ms, 1,173 trees in the village,
-- 204 of them set models): a tree is named once (id, or false for one that isn't a set model), the same address in
-- the list read later is the same tree, and only the props asked about are read. As find_interactables: gone
-- addresses drop out, all are named again every 30 s, and nothing is kept while a load runs.
local bt_ids, bt_ids_t = {}, -100
local reg_ids, reg_params, reg_t = {}, {}, -100
local function read_trees()
    local out, n = {}, 0
    -- the interactable and saved ones first (any set model with a tree whose id is in G.inter or G.saved)
    if next(G.inter) or next(G.saved) then
        local now, keep = os.clock(), steady_now()
        if not keep or now - bt_ids_t > 30 then bt_ids, bt_ids_t = {}, now end
        local seen = {}
        for _, bt in ipairs(find_all("via.behaviortree.BehaviorTree") or {}) do
            local a = bt:get_address()
            local ga, go = owner_addr(bt)
            local e, id = bt_ids[a], nil
            local same = e and e.go == ga
            if same then id = e.id                             -- the same tree on the same object (review 2026-11-30)
            elseif ga then
                local ok, v = pcall(function()
                    local name = go:call("get_Name")
                    if not name:match("^sm%d+_") then return false end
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
            if id ~= nil then seen[a] = { id = id, go = ga, kind = kind ~= "twin_wait" and kind or nil } end
            if id and (G.inter[id] or G.saved[id]) and not G.crates[id] then
                if kind == "twin" or kind == "twin_ic" or kind == "twin_wait" then G.twin[id] = true end
                local key = coop8_gimmicks_tree_key(id, kind, G.inter[id] == true)
                if key and not out[key] then
                    pcall(function()
                        if (bt:call("getTreeCount") or 0) > 0 then
                            local st = bt:call("getCurrentNodeName", 0)
                            if st and st ~= "" then out[key] = { bt = bt, state = tostring(st), go = go, lic = kind == "twin_ic" } n = n + 1 end
                        end
                    end)
                end
            end
        end
        bt_ids = keep and seen or {}
    end
    return out, n
end
local function read_regs(out, n)
    -- The story's set / check registers (2026-11-30, profile: 260 of them with 311 entries in the village; naming every
    -- target each look cost 8-12 ms). Per entry (its register's address and its index) the target's id is kept once
    -- known, false for a target that is no prop of ours (not a set model with a tree: not looked at again), nothing
    -- for an entry without a live target (looked at again each time). A kept prop's target is still read each look:
    -- TargetObj is a GameObjectRef, read here it gives the live object, or nil once the prop is gone. (The data's cached
    -- "Target" field can still point at a destroyed object: get_Name on it threw 15,000 game exceptions in ten
    -- minutes, 2026-11-27.) The same refresh rules as the trees above.
    local now, keep = os.clock(), steady_now()
    if not keep or now - reg_t > 30 then reg_ids, reg_params, reg_t = {}, {}, now end
    local ids_seen, params_seen = {}, {}
    for _, tn in ipairs({ "app.RegisterFsmStateSet", "app.RegisterFsmStateCheck" }) do
        local list = find_all(tn)
        if not list then return nil end
        for _, c in ipairs(list) do
            local params = safe(c.get_field, c, "parameter")       -- (read every look: never a kept list)
            local pa = params and params:get_address()
            local cnt = pa and reg_params[pa]
            if pa and not cnt then cnt = safe(params.call, params, "get_Count") or 0 end
            if pa then params_seen[pa] = cnt end
            for i = 0, (cnt or 0) - 1 do
                local key = pa .. "." .. i
                local id = reg_ids[key]
                if id == false then ids_seen[key] = false
                else
                    local d = safe(params.call, params, "get_Item", i)
                    local tgt = d and safe(d.get_field, d, "TargetObj")
                    local bt = nil
                    if tgt and id == nil then
                        local name = safe(tgt.call, tgt, "get_Name")
                        if name and not name:match("^sm%d+_") then id = false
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
    if keep then reg_ids, reg_params = ids_seen, params_seen else reg_ids, reg_params = {}, {} end
    G.props = n
    return out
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
local function set_state(p, id, state, why)
    if id:sub(-2) == "#P" and not coop8_gimmicks_p_carry(state, p.state) then return end     -- (forward only, no events)
    if p.lic then                    -- a prop's logic tree ("<id>#L", see tree_kind): at rest only, never mid-way here
        local acc = coop8_gimmicks_logic_accept(p.state, state)
        if acc == "same" then return end
        if acc ~= "apply" then
            log(id .. ": friend's " .. state .. " not taken (" .. (acc == "busy" and ("ours is at " .. p.state) or "not at rest") .. ")")
            return
        end
        if safe(p.bt.call, p.bt, "hasNode(System.String)", state) ~= true then log(id .. ": no state " .. state .. " here") return end
        local now = os.clock()
        G.applying[id] = { state = state, t = now }
        G.applying[id:sub(1, -3)] = { state = "-", t = now }     -- its motion tree follows by itself: not sent back
        local ok = pcall(p.bt.call, p.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", state, 0, nil)
        G.applied = G.applied + 1
        log(id .. ": " .. p.state .. " -> " .. state .. " (" .. why .. "), ok=" .. tostring(ok))
        -- a kicked barricade (sm83_252_WoodBaricade_00_Break3_00) has both trees: its kick is its logic's (below)
        if ok and state == "End" and p.go and safe(p.bt.call, p.bt, "hasNode(System.String)", "KickCheck") == true then
            break_barricade(p.go, id:sub(1, -3))
        end
        return
    end
    if p.state == state then return end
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
    if safe(p.bt.call, p.bt, "hasNode(System.String)", state) ~= true then log(id .. ": no state " .. state .. " here") return end
    G.applying[id] = { state = state, t = os.clock() }
    -- (a prop's puzzle logic, "<id>#P": its motion tree follows by itself, not sent back)
    if id:sub(-2) == "#P" then G.applying[id:sub(1, -3)] = { state = "-", t = os.clock() } end
    local ok = pcall(p.bt.call, p.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", state, 0, nil)
    -- only barricades that are kicked down (their tree has KickCheck): the window barricades Ethan puts up himself
    -- (sm83_258, PropsBarricadeWindowAddableParam) also end in "End", meaning boards PLACED (bot B, 2026-11-29)
    if ok and state == "End" and p.go and safe(p.bt.call, p.bt, "hasNode(System.String)", "KickCheck") == true then break_barricade(p.go, id) end
    G.applied = G.applied + 1
    log(id .. ": " .. p.state .. " -> " .. state .. " (" .. why .. "), ok=" .. tostring(ok))
end

-- Item pickups (2026-11-27): in third person picking something up plays no body animation at all (the bot's
-- forced pickup: start/end counts went 0 -> 1, nothing on any motion layer). So the friend sees a reach: we send
-- where we picked something up, their game plays the hand gesture on our body (coop8_ghost_gesture).
--   wpick <x> <y> <z>
G.pick_counts = G.pick_counts or {}
local pick_t = 0
function poll_pickups(now)
    if now - pick_t < 0.5 then return end     -- (as often as when it ran inside poll, before it got its own turn)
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
    local d = coop8_gimmicks_logic_decide(act, p.state, me.jacked, me.x, me.y, me.z, now)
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
    local key, bt = set_model_of(inter and safe(inter.call, inter, "get_GameObject"))
    if not key then return end
    local now = os.clock()
    for k, a in pairs(G.lact) do if now - a.t > LOGIC_ACT_FOR then G.lact[k] = nil end end
    local st = (safe(bt.call, bt, "getTreeCount") or 0) > 0 and safe(bt.call, bt, "getCurrentNodeName", 0) or nil
    local from = st and st ~= "" and tostring(st) or G.known[key]
    G.lact[key] = { t = now, from = from }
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
local function poll(now)                  -- one turn: the interactables (one kind) and the trees
    if now - poll_t < POLL_EVERY then return end
    poll_t = now
    pcall(find_interactables, now)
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
local function poll_regs(now)             -- the next turn: the registers, then what changed
    if not tree_cur then return end
    local cur = read_regs(tree_cur, tree_n)
    tree_cur = nil
    if not cur then return end
    local pending_left = settled_now() and PENDING_PER_LOOK or 0
    local me = nil                        -- our player, read once (for the props' logic)
    for id, p in pairs(cur) do
        local was = G.known[id]
        local ap = G.applying[id]
        if ap and now - ap.t > APPLY_GUARD then G.applying[id] = nil ap = nil end
        -- (a prop's logic isn't counted: it goes out only after our own player's interaction, never by itself, and a
        -- drawer opened and shut twice is 8 changes)
        if was ~= nil and was ~= p.state and not ap and not G.muted[id] and not p.lic then
            local h = G.flips[id] or {}
            h[#h + 1] = now
            while #h > 0 and now - h[1] > 30 do table.remove(h, 1) end
            G.flips[id] = h
            if #h > 5 then G.muted[id] = true log(id .. ": changes by itself (" .. #h .. " times in 30 s), not shared") end
        end
        if p.lic then                       -- a prop's logic: only at rest, after our own player's interaction
            if me == nil then me = our_player() or false end
            if me then logic_look(id, p, me, now) end
        elseif was ~= nil and was ~= p.state and not ap and not G.muted[id] and not G.pending[id]
            and (id:sub(-2) ~= "#P" or coop8_gimmicks_p_carry(p.state, nil)) then
            if coop8_send_event then coop8_send_event("fsm " .. id .. " " .. p.state:gsub("%s", "_")) G.sent = G.sent + 1 end
            G.mine = G.mine or {}
            G.mine[id] = p.state:gsub("%s", "_")
        end
        local want = G.pending[id]          -- the friend set it before the prop was loaded here (or before we settled)
        if want and pending_left > 0 then
            pending_left = pending_left - 1
            local sync = G.pending_sync[id]
            G.pending[id], G.pending_sync[id] = nil, nil
            -- a re-sync line goes only onto a copy that still looks untouched (as when it arrives: see fsmsync)
            if not sync or ((looks_untouched(p) or id:sub(-2) == "#P") and not G.muted[id]) then
                set_state(p, id, want, sync and "friend's, re-sync, from before it loaded here" or "friend's, from before it loaded here")
            end
        end
    end
    local known = {}
    for id, p in pairs(cur) do known[id] = p.state end
    G.known = known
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
    if not (name and p) or not name:match("^sm%d+_") then return nil end
    local id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)
    if safe(go.call, go, "getComponent(System.Type)", box) then
        if not coop8_gimmicks_crate_shared(id) then return false end
        if shared then return true end
        -- "crate <id>" breaks the friend's: only for a crate broken here (final review 2026-12-07); whole: nothing yet
        local bt = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        local node = bt and safe(bt.call, bt, "getCurrentNodeName", 0)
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
function coop8_gimmicks_p_carry(friend, ours)
    friend = tostring(friend or "")
    if friend == "" or p_untouched(friend) then return false end
    if friend:find("Event") or friend:find("Jack") then return false end
    if ours == nil then return true end
    return ours ~= friend and p_untouched(ours) and true or false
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
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local px, py, pz = text:match("^wpick (%S+) (%S+) (%S+)$")
    if px then
        if coop8_ghost_gesture and friend_near(tonumber(px), tonumber(py), tonumber(pz), 2.5) then pcall(coop8_ghost_gesture, 3160, 1.0) end
        return
    end
    local sid, sstate = text:match("^fsmsync (%S+) (%S+)$")
    if sid then
        -- not settled yet (just after a load): in turn, once settled (no full read of the props meanwhile)
        if not settled_now() then G.pending[sid], G.pending_sync[sid] = sstate, true return end
        local cur = read_props()
        local p = cur and cur[sid]
        if p and p.state ~= sstate and (looks_untouched(p) or sid:sub(-2) == "#P") and not G.muted[sid] then set_state(p, sid, sstate, "friend's, re-sync")
        elseif not p then G.pending[sid], G.pending_sync[sid] = sstate, true end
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
    if p then set_state(p, id, state, "friend's") else G.pending[id], G.pending_sync[id] = state, nil end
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
            if not bt then return end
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
    if now - crate_t < 0.5 then return end
    crate_t = now
    local cur = crates_now()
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
        if p then
            if now - p > CRATE_PENDING_FOR or break_crate(id, c, "friend's, waited for it") then G.crate_pending[id] = nil end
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
    local c = crates_now()[id]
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
    if now - cage_t < 0.5 then return end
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
local SLOT_PENDING_FOR = 1800
G.slot_state, G.prog_state = G.slot_state or {}, G.prog_state or {}
G.slot_pending, G.prog_pending, G.slot_applying = G.slot_pending or {}, G.prog_pending or {}, {}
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
-- every item-use slot under a set model: id -> { bt, node }; and their progress targets: id -> { pc, prog }
local function slots_now()
    local slots, progs = {}, {}
    for _, p in ipairs(find_all("app.ItemUseCheckParam") or {}) do
        pcall(function()
            local go = p:call("get_GameObject")
            local parent = go:call("get_Transform"):call("get_Parent")
            local id = parent and anchored_id(parent:call("get_GameObject"))
            if not id then return end
            local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            if not bt or (safe(bt.call, bt, "getTreeCount") or 0) == 0 then return end
            -- two slots whose parents share a name under one set model get the same id: the last one read wins.
            -- Logged once per id (review M15, 2026-11-29); the ids stay as they are (both games make the same ones)
            if slots[id] and not G.slot_dup_logged[id] then
                G.slot_dup_logged[id] = true
                log("two item slots share the id " .. id .. ": only one of them is shared")
            end
            slots[id] = { bt = bt, node = safe(bt.call, bt, "getCurrentNodeName", 0) }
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
local function use_slot(id, s, why)
    if s.node == "Success" then return true end
    G.slot_applying[id] = os.clock()
    local node = safe(s.bt.call, s.bt, "hasNode(System.String)", "RemoveItem") and "RemoveItem" or "Success"
    local ok = pcall(s.bt.call, s.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", node, 0, nil)
    log(string.format("item slot %s: used here too (%s): %s -> %s, ok=%s", id, why, tostring(s.node), node, tostring(ok)))
    return ok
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
local function slot_ready(now, s)
    if coop8_settled and not coop8_settled(now) then return false end
    if coop8_event_running and coop8_event_running(now) then return false end
    return s == nil or (s.node ~= nil and s.node ~= "Init")
end
local slot_t = 0
local function poll_slots(now)
    if now - slot_t < 0.5 then return end
    slot_t = now
    local settled = coop8_settled == nil or coop8_settled(now) == true      -- (coop8_story.lua: loaded and steady)
    local slots, progs = slots_now()
    for id, s in pairs(slots) do
        local was = G.slot_state[id]
        G.slot_state[id] = s.node
        local mine = not (G.slot_applying[id] and now - G.slot_applying[id] < 10)
        if s.node == "Success" and was and was ~= "Success" and was ~= "Init" and mine and settled and coop8_send_event then
            coop8_send_event("useslot " .. id)
            log("item slot " .. id .. ": used here, told the friend")
        end
        local p = G.slot_pending[id]
        if p and (now - p > SLOT_PENDING_FOR or (slot_ready(now, s) and use_slot(id, s, "friend's, waited for it"))) then G.slot_pending[id] = nil end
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
    for id, s in pairs(slots) do if s.node == "Success" then out[#out + 1] = "useslot " .. id end end
    for tid, t in pairs(progs) do if (t.prog or 0) > 0 then out[#out + 1] = string.format("prog %s %d", tid, t.prog) end end
    -- and the ones seen placed earlier this session where they aren't loaded now (review 2026-11-29: the friend
    -- reloaded at the crest gate while this game had moved on, nothing came back, and the gate stayed shut there)
    for id, node in pairs(G.slot_state) do if node == "Success" and not slots[id] then out[#out + 1] = "useslot " .. id end end
    for tid, n in pairs(G.prog_state) do
        if not progs[tid] and (tonumber(n) or 0) > 0 then out[#out + 1] = string.format("prog %s %d", tid, tonumber(n)) end
    end
    return out
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local now = os.clock()
    local sid = text:match("^useslot (%S+)$")
    if sid then
        local s = (slots_now())[sid]
        if not (s and slot_ready(now, s) and use_slot(sid, s, "friend's")) then G.slot_pending[sid] = now end
        return
    end
    local tid, n = text:match("^prog (%S+) (%d+)$")
    if tid then
        n = tonumber(n)
        local _, progs = slots_now()
        local t = progs[tid]
        if not (t and slot_ready(now, nil) and set_prog(tid, t, n, "friend's")) then G.prog_pending[tid] = { t = now, n = n } end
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
local KD_PENDING_FOR = 1800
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
                        door = go:call("getComponent(System.Type)", sdk.typeof("app.DoorBehavior")) }
                    return
                end
            end
        end)
    end
    return out
end
local function end_keydoor(id, k, why)
    if k.node == "End" then return true end
    G.kd_applying[id] = os.clock()
    if safe(k.door.call, k.door, "IsLocked") == true then pcall(k.door.call, k.door, "SetInnerLock", false, false, false) end
    local ok = pcall(k.bt.call, k.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "End", 0, nil)
    log(string.format("key door %s: used here too (%s): %s -> End, ok=%s", id, why, k.node, tostring(ok)))
    return ok
end
local kd_t = 0
local function poll_keydoors(now)
    if now - kd_t < 0.5 then return end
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
G.gs_state, G.gs_pending, G.gs_applying = G.gs_state or {}, G.gs_pending or {}, G.gs_applying or {}
G.gb_state, G.gb_pending = G.gb_state or {}, G.gb_pending or {}
function coop8_gimmicks_success_send(was, now_ok, applied_here, settled)
    return was == false and now_ok == true and not applied_here and settled == true
end
local function successes_now()
    local out = {}
    local box = sdk.typeof("app.PropsBreakItemBoxParam")
    for _, c in ipairs(find_all("app.PropsConfigure") or {}) do
        pcall(function()
            local go = c:call("get_GameObject")
            local name = go:call("get_Name")
            if not name:match("^sm%d+_") or name:match("c%d+e%d+") or go:call("getComponent(System.Type)", box) then return end
            local st = c:call("get_status")
            if not st then return end
            local p = go:call("get_Transform"):call("get_Position")
            -- two copies under one name and place (a pooled prop's stale copy, as crates): the lit one counts, so the
            -- pair never reads lit, unlit, lit by the list's order (bots 2026-12-19: the castle's windows read unlit,
            -- then lit, right after a load)
            local id = string.format("%s@%.1f,%.1f,%.1f", name:gsub("%s", "_"), p.x, p.y, p.z)
            local ok, br = st:get_field("GimmickSuccess") == true, st:get_field("Broken") == true
            local e = out[id]
            if not e then out[id] = { c = c, ok = ok, br = br }
            else
                if ok and not e.ok then e.ok, e.c = true, c end
                if br and not e.br then e.br, e.cb = true, c end
            end
        end)
    end
    return out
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
    if now - gs_t < 1.0 then return end
    gs_t = now
    local settled = settled_now()
    for id, s in pairs(successes_now()) do
        local was = G.gs_state[id]
        G.gs_state[id] = s.ok
        local applied = G.gs_applying[id] and now - G.gs_applying[id] < 10
        if coop8_gimmicks_success_send(was, s.ok, applied, settled) and coop8_send_event then
            coop8_send_event("gsuccess " .. id)
            log("prop " .. id .. ": success here, told the friend")
        end
        local p = G.gs_pending[id]
        if p and (now - p > KD_PENDING_FOR or (slot_ready(now, nil) and set_success(id, s, "friend's, waited for it"))) then G.gs_pending[id] = nil end
        local wb = G.gb_state[id]
        G.gb_state[id] = s.br
        if coop8_gimmicks_success_send(wb, s.br, applied, settled) and coop8_send_event then
            coop8_send_event("gbroken " .. id)
            log("prop " .. id .. ": broken here, told the friend")
        end
        local pb = G.gb_pending[id]
        if pb and (now - pb > KD_PENDING_FOR or (slot_ready(now, nil) and set_broken(id, s, "friend's, waited for it"))) then G.gb_pending[id] = nil end
    end
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_gimmicks_gen ~= GEN then return nil end
    local out, seen = {}, {}
    for id, s in pairs(successes_now()) do
        seen[id] = true
        if s.ok then out[#out + 1] = "gsuccess " .. id end
        if s.br then out[#out + 1] = "gbroken " .. id end
    end
    for id, ok in pairs(G.gs_state) do if ok == true and not seen[id] then out[#out + 1] = "gsuccess " .. id end end
    for id, br in pairs(G.gb_state) do if br == true and not seen[id] then out[#out + 1] = "gbroken " .. id end end
    return out
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_gimmicks_gen ~= GEN then return end
    local kind, id = text:match("^g(%l+) (%S+)$")
    if not (id and (kind == "success" or kind == "broken")) then return end
    local now = os.clock()
    local s = successes_now()[id]
    if kind == "success" then
        if not (s and slot_ready(now, nil) and set_success(id, s, "friend's")) then G.gs_pending[id] = now end
    elseif not (s and slot_ready(now, nil) and set_broken(id, s, "friend's")) then G.gb_pending[id] = now end
end

-- The looks take turns, one turn a frame (2026-11-30, profile: all came due on the same frame twice a second, one
-- hitch of up to 40 ms): the slots with the props' trees, the props' registers and what changed (the frame after:
-- the slots still come first, a gate's own opening follows them, so "useslot" goes out before its motion state's
-- "fsm"), then the crates, the cages, the pickups.
local turn = 0
re.on_frame(function()
    if coop8_gimmicks_gen ~= GEN then return end
    turn = turn % 5 + 1
    local ok, err = true, nil
    if turn == 1 then
        ok, err = pcall(poll_slots, os.clock())
        if not ok then log("slot poll error: " .. tostring(err)) end
        ok, err = pcall(poll_keydoors, os.clock())
        if not ok then log("key door poll error: " .. tostring(err)) end
        ok, err = pcall(poll_successes, os.clock())
        if not ok then log("prop success poll error: " .. tostring(err)) end
        ok, err = pcall(poll, os.clock())
        if not ok then log("poll error: " .. tostring(err)) end
    elseif turn == 2 then
        ok, err = pcall(poll_regs, os.clock())
        if not ok then log("poll error: " .. tostring(err)) end
    elseif turn == 3 then
        ok, err = pcall(poll_crates, os.clock())
        if not ok then log("crate poll error: " .. tostring(err)) end
    elseif turn == 4 then
        ok, err = pcall(poll_cages, os.clock())
        if not ok then log("cage poll error: " .. tostring(err)) end
    else
        ok, err = pcall(poll_pickups, os.clock())
        if not ok then log("pickup poll error: " .. tostring(err)) end
    end
end)
log("loaded (generation " .. GEN .. ")")
