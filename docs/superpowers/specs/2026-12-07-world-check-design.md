# The world check: compare both worlds and fix every difference (design, 2026-12-07)

## Why

village-coop shares the world one kind of thing at a time (doors, props, cages, pickups, enemies, story steps), each
with its own events. Anything an event misses stays different for good: a lost message, an area that wasn't loaded,
a kind nobody wrote a sync for, a load. Playtests keep finding these one by one (the closet that had to be opened
twice, doors, the knife crate). The owner wants every difference found and fixed ("fix everything", 2026-12-07),
and earlier asked for a debug aid for playtests: the check's log is that aid.

## Goals

- Both games regularly compare everything the game itself saves about the world, plus the story's progress, and
  fix what differs, in loaded areas and in areas the player isn't in.
- Every difference found and every fix is logged with what, where, both values and which game's value won.
- It catches what the event-by-event sync misses without fighting it.

Non-goals: the player's own things (inventory, Lei, weapons, upgrades, files, map, recipes, shop: per player by
design; coop8_kit.lua); cutscenes; save files; enemy positions and health while alive (coop8_enemies.lua).

Anti-goals (a failure even if it "works"): a fix that moves something under a player (a door shutting on someone,
a drawer closing mid-use, a prop changing during its event); a fix that replays a story trigger or spawns a fight
twice; undoing a player's own fresh action; a crash from writing game state at the wrong moment; noticeable
traffic or frame time.

## What the game gives us (checked on the bots, 2026-12-07)

- `app.GlobalService.get_sSaveMarkerHolder()`: field `SaveMarkerList` = every saved object loaded now (343 in the
  village with the house loaded: enemy spawns, behaviour-tree props, item spawns, props, breakable rigidbodies,
  doors, zones); field `SaveRoomDataList` = the stored records of objects in areas not loaded now (380-488).
- Each object's record: `component:call("GetSaveSection")` returns ONE live object per component (the same each call);
  its fields describe the state (a door: `InnerLock`, `FixedUntilPlayerApproachDoorStateHash`, ...; a prop:
  `Broken`, `GimmickSuccess`, `GimmickProgress`; an item spawn: `ItemStackNum`, `IsSpawned`, `IsCompleted`, ...).
- Records are keyed by the record's own `SaveGuid` (not the marker's: they differ). Both games use identical IDs
  (343/343 markers, 380/380 room records compared).
- The whole story is `app.LevelFlowManager` field `ProgressiveNumberList` (73 flows), identical between the bots.
- `WriteBackSaveData(record)` on a loaded object changes the record and some flags (a door's lock) but NOT what is
  in the world: an open door stayed open, an item "taken" stayed on the ground.
- Writing a record of an UNLOADED object in `SaveRoomDataList` works through the game's own load: a door written as
  "open" while its area was unloaded loaded open; a drawer's `GimmickSuccess` survived unload and load.
- From Lua, these holders' `get_X` getters return nil: read the fields. A Guid's `ToString()` is garbage: format it
  from `mData1..3`, `mData4_0..7`.
- Probes: dev/re8_coop_map/probes (p_world_ids, p_section, p_writeback, p_wb2).

## Approaches

| | How | Trade-off |
|---|---|---|
| A. Report only | compare, log, show a count | safe, fixes nothing |
| B. Report and fix known kinds | fix doors/props/cages with the mod's drivers, report the rest | some kinds stay different |
| C. Fix everything (chosen by the owner) | every difference in a classified kind is fixed: loaded objects by a driver per kind, unloaded ones by writing the stored record; unclassified kinds are reported until classified (owner's choice) | most work; needs guards so fixes never move things under a player |

The game's load function alone cannot fix loaded objects (measured above), so C uses it only for unloaded areas.

## Design

**1. Census (each game, every 5 s while linked and in plain play; at once after a hello or a load):**
- Walk `SaveMarkerList` (loaded) and `SaveRoomDataList` (stored). For each record: its key (record Guid as 32 hex),
  its kind (record type name), and its state = its fields in a fixed order, numbers and booleans as text, lists
  flattened, Guid fields and positions/rotations left out (an item spawn's `Position` is a float the two games may
  round apart). Hash the state (32-bit, in Lua).
- Story: the 73 `ProgressiveNumberList` numbers.
- Work is spread over frames (at most ~60 records per frame) so no frame costs more than ~0.3 ms (measure).

**2. Exchange (over the reliable events, `coop8_send_events`; R8E2 makes them arrive):**
- `wsum <n> <hash>` x 64 buckets (records split by their key's first byte): ~1 KB every 5 s.
- For a bucket that differs: `wkeys <bucket> <key>:<hash> ...`; for a key that differs or that only one game has:
  `wrec <key> <kind> <field>=<value> ...`. Only the differing records' fields travel.
- Story: `wstory <flow>=<n> ...` only for flows that differ (the story sync, coop8_story.lua, then moves the one
  behind; the check only logs it).

**3. Who wins, per field (my call; the owner can override):**
- Progress wins, whoever has it: broken over whole, solved over not, higher puzzle progress, taken over there
  (item spawn `IsCompleted` / lower `ItemStackNum`), unlocked over locked, a one-time interaction done over not done.
  These only ever move forward in the game, so the more advanced value is the true one.
- Back-and-forth states (a door's open/shut, a prop's behaviour-tree state that can go back): the host's value wins,
  as doors already do (host wins within 2 s of its own send); not while either player is near (below).
- Each player's own: item spawns marked as each player's own pickups by coop8_items (treasures, the tutorial crate
  sm83_015, enemy-drop slots), the player's own singletons. Never fixed, not reported.
- Enemy spawn records and zone records (`EnemySpawnInfo`, `SpawnZone`, `GenerateZone`, `ResumeZone`, `KillZone`,
  `SuspendZone`): reported only; coop8_enemies and the story own them (a zone fix could start a fight twice).
- Behaviour-tree prop states (`PropsBehaviorTreeSave`): the records don't say which states can go back. A state
  that looks done beats one that looks untouched (the rule the gimmicks' re-sync `fsmsync` already uses, its
  `untouched()` name test); between two done-looking states the host wins. (My call: plain host-wins would revert a
  guest's lost forward change.)
- After a drop-in (the guest joined from its own save): what the guest's save had before the join doesn't count,
  as coop8_join.lua already rules ("the joiner's save must not move the host's game"). At the first full census
  after the join the guest takes the host's value for every differing record and keeps that as its baseline; from
  then on the rules above apply to changes made while linked. (My call, from coop8_join's rule.)
- Everything the event drivers leave unshared on purpose stays unshared: passages (closets, fence gates an event
  carries you through), a prop's `#L` logic tree not used by our own player, props muted for changing by
  themselves, story helper trees and cutscene-actor props (`c<nn>e<nnn>`), and coop8_items' each-own items
  (weapons, maps, upgrade parts, recipes, and supplies when "Supplies: Each your own" is set). One skip list, read
  from the drivers' own tests, so the check and the drivers can never disagree.
- Kinds and fields nobody has classified yet (trigger flags, counters, timers): reported only, never fixed, until
  a playtest log shows the kind really differs and it is classified into one of the rules above (owner,
  2026-12-07: "Report until classified"). Classified kinds live in one table in the code, so adding one is a line.

**4. Fixing a loaded object (with the mod's existing drivers, by kind):**
- Door: coop8_world's door request (open/shut, front) and `SetInnerLock` for a lock.
- Behaviour-tree prop (`PropsBehaviorTreeSave`): coop8_gimmicks' fsm state set (the `fsm` path, by state name hash).
- Prop (`PropsConfigure`): `get_PropsReference():get_propsOrder()` -> `PropsSuccessGimmickSet` /
  `PropsSetProgressGimmick` / `PropsBreakSet`.
- Breakable rigidbody: `PhysicsRigidbody.setBreakImmediateFromOutSide()`.
- Item spawn taken by the friend: coop8_items' pickup removal (the `ipick` path).
- One-time interaction (`InteractOnceSave`): write the record (its effect is the prop's, fixed above).
- A classified kind without a driver yet: write the record and report "fixed on next load". Drivers are added
  kind by kind as playtest logs show them.
- Then write the record too, so a later unload stores the right state.

**5. Fixing an unloaded object:** set the winning fields on its record in `SaveRoomDataList`; the game's own load
applies it when the area loads. A record the game never stored (an area this game never visited) is left alone and
fixed when it first loads.

**6. Guards (a fix waits, it is never dropped, and is re-checked before it is made):**
- Only while both games are in the same chapter and their story numbers match (no `wstory` difference): a record
  written "done" ahead of its story step could leave the behind game's flow waiting forever, and a chapter's copy
  of the village reuses spot names. Story catch-up (coop8_story) runs first; the check fixes once it is in step.
  (My call.)
- Not within 4 m of either player (a door: either player inside its 4 m keep-open box), not while the object is in
  an interaction or event (the gimmicks' mid-interaction and jack rules), not during a cutscene, load or menu.
- Not within 10 s of either game's own change to that object (the event sync gets first go; an echo can't fight it).
- At most 4 fixes a second; a record fixed 3 times in a minute is left and logged (a fight between the games).
- A setting "World check: Fix / Report only / Off" (Session page and F9), default Fix; Report only is the safety
  valve for a playtest.

**7. Seen by players and in logs:**
- Log lines: `[coop8_check] differs <kind> <name>@<pos> <field> ours=<a> friend=<b> -> <fix|wait <why>|report>`
  and `fixed ...`; a 60 s summary.
- Session page line: "World check: in step" or "World check: 3 fixed, 1 waiting".

## Testing (bots, before any playtest)

- RED first where the bug exists today: break a crate / solve a prop / take an item in A by calling the game
  directly (no event sent); today B never changes; with the check, B is fixed within 10 s.
- Unloaded: A changes a door while B is far away; B comes back to it open (the measured path).
- Guards: B's player inside a door's box: no fix until B leaves; a fresh own change is not undone; host wins on
  doors; each-own items untouched; zones only reported.
- Echo: no fix loops (the same record fixed back and forth) in a 10 min soak with both bots walking.
- Cost: census frame time with ~500 records (budget 0.3 ms per frame), traffic per minute.
- The existing suite (run_tests.py) still passes.

## Left to the builder

- Exact field lists per kind for the state hash (from the record types in the type list).
- How the census is split over frames; the hash function.
- Where it lives: a new `coop8_check.lua` with hooks into coop8_world / coop8_gimmicks / coop8_items drivers
  (exported as globals, as the mod already does).
- Whether `RegisterTmpSaveSection` can create a record for an area never visited (later).
