# World Check Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Both games compare every saved world record and the story's progress every 5 s, and fix each difference
in a classified kind (loaded objects through the existing drivers, unloaded ones by writing the stored record),
reporting everything else.

**Architecture:** One new script, `reframework/autorun/coop8_check.lua`: census (walk the save-marker list and the
stored room records, hash each record's fields), exchange (bucket sums -> keys -> records over the reliable events),
decide (pure rule functions), fix. Loaded objects are fixed by asking the winning game to send that object's normal
driver event (`door`, `fsm`, `ipick`...), so the drivers' own rules and skip lists still decide; each driver exports
two small functions for that. Unloaded objects: the winner sends the fields, the loser writes its stored record.

**Tech Stack:** REFramework Lua (RE8), the mod's event channel (`coop8_send_event`, `coop8_event_handlers`), bot
harness in dev/bottest (Python `run_tests.py`, `reload.py`, `start_pair.py`; Lua tests in `dev/bottest/snip/t_*.lua`).

**Spec:** docs/superpowers/specs/2026-12-07-world-check-design.md (approved 2026-12-07). Probes and measured facts:
dev/re8_coop_map/README.md and dev/re8_coop_map/probes/.

## Global Constraints

- Test only on the bot copies (A = C:\RE8-coop-test2, B = C:\RE8-coop-test); never the owner's game or saves.
- No commits, tags or pushes without the owner's yes: each task ends with its files listed for the release commit.
- New files and coop8_world/menu/ghost/gimmicks/lobby/pausemenu.lua and snips: LF. coop8_items/story/join.lua and
  SYNC_STATUS.md: CRLF. Edit with EOL-preserving Python, not tools that change endings.
- Read the holders' fields, never their getters: `SaveMarkerList`, `SaveRoomDataList`, `SaveSection`,
  `SaveComponent`, `SaveGuid`, `ProgressiveNumberList` (dictionary `_entries[i].key/value`). Records come from
  `component:call("GetSaveSection")` (one live object per component).
- A record's key is its OWN `SaveGuid` (not the marker's), formatted `%08x%04x%04x` + `mData4_0..7` as `%02x`
  (32 hex). Never `Guid:ToString()`.
- Fields left out of the state: any Guid, `SectionName`, any `via.vec3`/`via.Quaternion`/float position or rotation.
- Cadence 5 s; 64 buckets by the key's first two hex digits mod 64; at most 60 records walked per frame; at most 4
  fixes a second; a record fixed 3 times in 60 s is left and logged.
- Near = 4 m from either player (a door: either player inside its keep-open box); own-change quiet time 10 s.
- Log prefix `[coop8_check]`; line forms (exact): `differs <kind> <name>@<x>,<y>,<z> <field> ours=<a> friend=<b> -> <fix|wait <why>|report>`,
  `fixed <kind> <name>@<x>,<y>,<z> <field> <a>-><b> (<loaded|stored>)`, and every 60 s
  `summary differs=<n> fixed=<n> waiting=<n> reported=<n>`.
- Setting `world_check` in coop_settings.json: "fix" (default) | "report" | "off"; menu label "World check",
  values "Fix" / "Report only" / "Off".
- Unclassified kinds and fields: report only (owner, 2026-12-07).

## Review Focus

1. Both players at the same object at once (the friend opening the drawer the census wants to fix): no fix while
   either is within 4 m or interacting. Test in Task 6 (`t_check_guards` case "near").
2. A load or chapter change mid-exchange (records vanish between sums and keys): stale keys are ignored, no error.
   Test in Task 3 (`t_check_exchange` case "vanished key").
3. A drop-in guest with a further-progressed save: its pre-join state never reaches the host. Test in Task 6
   (`t_check_rules` case "baseline").
4. Echo: two games fixing the same record back and forth. Test in Task 8 soak (`t_check_soak.py`: 0 records fixed
   3 times).
5. A record type the game adds that no table knows (e.g. a new DLC section): reported, never fixed, never an error.
   Test in Task 2 (`t_check_rules` case "unknown kind").

---

### Task 1: Census: keys, states and hashes

**Files:**
- Create: `reframework/autorun/coop8_check.lua` (generation guard like coop8_world.lua: `coop8_check_gen`)
- Create: `dev/bottest/snip/t_check_census.lua`
- Modify: `dev/bottest/run_tests.py` (TESTS row `("t_check_census", None, 0, None)`)

**Interfaces:**
- Produces: `coop8_check_key(guid_valuetype) -> string` (32 hex); `coop8_check_state(section) -> string`
  (`field=value;` in the type chain's field order, base types last, excluded fields left out);
  `coop8_check_hash(s) -> integer` (32-bit FNV-1a); `coop8_check_census_now() -> table`
  (`{ [key] = { kind = <record type name>, state = <string>, hash = <int>, comp = <component or nil>,
  stored = <bool>, name = <GameObject name or "?">, pos = {x,y,z} or nil } }`, a full walk in one call for tests);
  `coop8_check_story() -> table` (`{ [flow] = n }`); the frame-spread census in `re.on_frame` producing
  `CK.census` with the same shape, rebuilt every 5 s.

- [ ] **Step 1: Write `t_check_census.lua`** (bot B, the barn-house save):
  - `coop8_check_key` of the iron door `sm83_000_IronDoor_00_Door_Dynamic`'s record equals the key formatted by hand
    from its `mData` fields, and has 32 hex digits.
  - Two `coop8_check_census_now()` calls 0.1 s apart: same key set, every hash equal ("stable").
  - At least 300 loaded records, at least 1 stored; every key appears once.
  - Item spawn `SpawnInfo_ShotGun_Bullet_008`: its state contains `ItemStackNum=` and no `Position`.
  - Set the iron door record's `InnerLock` to the opposite (live record), census again: only that key's hash changed;
    set it back.
  - `coop8_check_story()` has 73 flows and `c02_1_Main` = 1000 in this save.
  - Returns `PASS <n loaded> <n stored>` or `FAIL <reasons>`.
- [ ] **Step 2: Run it** — `python -I run_tests.py B t_check_census` (bots up: `python -I start_pair.py`;
  test copy of coop8_check missing). Expected: `FAIL: no census functions`.
- [ ] **Step 3: Implement the five functions and the frame-spread census in coop8_check.lua.** Walk both lists;
  for stored records `comp = nil, stored = true`; name/pos from `comp:call("get_GameObject")` when loaded.
  The spread census keeps an index across frames and swaps `CK.census` in when a walk completes.
- [ ] **Step 4: Run** `python -I reload.py B check` then the test. Expected: `PASS 343 380`-like counts.
- [ ] **Step 5: Measure** the spread census on B: `t_check_census` also reports the worst frame cost of a
  census step (os.clock around each step over one full walk). Expected: under 0.3 ms per frame; if not, lower the
  60-records-per-frame cap until it is.

### Task 2: Classification and winner rules (pure)

**Files:**
- Modify: `reframework/autorun/coop8_check.lua`
- Create: `dev/bottest/snip/t_check_rules.lua`; run_tests row `("t_check_rules", None, 0, None)`

**Interfaces:**
- Produces: `coop8_check_class(kind, field) -> "progress"|"host"|"own"|"report"`;
  `coop8_check_winner(class, kind, field, ours, theirs, ctx) -> "ours"|"theirs"|"same"` where ctx =
  `{ host = bool, ours_untouched = bool, theirs_untouched = bool, baseline = bool }`.
- Tables (in the file, one line per entry): progress fields — `SaveDataSection_PropsConfigure.Broken` (true wins),
  `.GimmickSuccess` (true), `.GimmickProgress` (higher), `PhysicsRigidbody.SaveDataRigidbody.IsBroken` (true),
  `Spawn.SaveDataSection_ItemSpawnInfo.IsCompleted` (true), `.ItemStackNum` (lower),
  `SaveDataSection_Door.InnerLock` (false wins), `SaveDataSection_InteractOnceSave.PastInteract` (true);
  host fields — `SaveDataSection_Door.FixedUntilPlayerApproachDoorStateHash`, `.FixedUntilPlayerApproachIsOpenFront`,
  `.IsFixState`, `.FixStateHash`, `.FixStateDir`; `SaveDataSection_PropsBehaviorTree` (all, with the untouched rule);
  report kinds — `Spawn.SaveDataSection_EnemySpawnInfo`, `GenerateZone.SaveSection_GenerateZone`,
  `GenerateZoneInfluenceTrigger.*`, `SaveSection_PlayerReactionArea`, and any kind or field not in a table.

- [ ] **Step 1: Write `t_check_rules.lua`** with cases (expected result in brackets):
  Broken false/true [theirs]; Broken true/false [ours]; GimmickProgress 2/3 [theirs]; ItemStackNum 2/0 [theirs];
  InnerLock true/false [theirs]; door state hash, host=true [ours]; same, host=false [theirs];
  behaviour tree ours untouched, theirs done, host=true [theirs]; both done, host=false [theirs];
  baseline=true (guest after drop-in), Broken true/false, host=false [theirs: host's value];
  EnemySpawnInfo any field [class report]; kind "app.SaveDataSection_NewDlcThing" [class report] ("unknown kind");
  equal values [same].
- [ ] **Step 2: Run** `python -I run_tests.py B t_check_rules`. Expected: `FAIL: no rule functions`.
- [ ] **Step 3: Implement** the tables and the two functions. Baseline: when `ctx.baseline`, the host's value wins
  for every class except report/own.
- [ ] **Step 4: Run.** Expected: `PASS 13 cases`.

### Task 3: Exchange and differences

**Files:**
- Modify: `reframework/autorun/coop8_check.lua` (event handler registered with `coop8_event_handlers`)
- Create: `dev/bottest/snip/t_check_exchange.lua` (TCX, both bots); run_tests row `("t_check_exchange", "TCX", 30, None)`

**Interfaces:**
- Consumes: Task 1 census; `coop8_send_event(text)`; `coop8_settled(now)`.
- Produces: events `wsum <bucket>:<hash> ...` (all 64 in one event), `wkeys <bucket> <key>:<hash> ...`,
  `wrec <key> <kind> <field>=<value> ...` (fields of the record, Task 1 order), `wstory <flow>=<n> ...`;
  `CK.diff` = `{ [key] = { kind, name, pos, fields = { [field] = { ours, theirs } }, seen_t } }`;
  `coop8_check_diffs() -> table` (CK.diff) for tests and the menu. A key in `wkeys`/`wrec` that is not in our census
  (vanished after a load) is skipped silently; a key only the friend has is recorded with `ours = nil`.

- [ ] **Step 1: Write `t_check_exchange.lua`:** in B only, set the iron door's live record `InnerLock` to the
  opposite and the record of `InteractDrawer` at 111.6,-24.9,115.1 `GimmickSuccess` true (no event sent); in A wait
  up to 15 s for `coop8_check_diffs()` to hold exactly those two keys with the right ours/theirs; also send A a
  `wkeys` with a made-up key (case "vanished key": no error, not in the diffs); then put B's records back and wait for
  the diffs to empty. PASS line: `TCX PASS 2 diffs in <s> s, cleared in <s> s`.
- [ ] **Step 2: Run** `python -I run_tests.py AB t_check_exchange` (after `reload.py AB check`). Expected: FAIL (no exchange).
- [ ] **Step 3: Implement** sums every 5 s after a census completes; on a differing bucket send its keys; on a
  differing key send `wrec`; build CK.diff; story sums the same way (`wstory`); log each new difference once
  (exact line form in Global Constraints, `-> report` until Task 4 decides).
- [ ] **Step 4: Run.** Expected: `TCX PASS`. Note the traffic: bytes of check events per minute while nothing differs
  (expected about 12 KB/min) in the PASS line.

### Task 4: Fix loaded objects through the drivers

**Files:**
- Modify: `coop8_world.lua`, `coop8_gimmicks.lua`, `coop8_items.lua` (CRLF), `coop8_check.lua`
- Create: `dev/bottest/snip/t_check_fix_loaded.lua` (TCF); run_tests row `("t_check_fix_loaded", "TCF", 40, None)`

**Interfaces:**
- Produces, per driver (nil when the driver does not share this object — that is the skip list):
  `coop8_world_event_for(component) -> string|nil` (the `door ...` event it would send now);
  `coop8_gimmicks_event_for(component) -> string|nil` (`fsm ...`, cage or crate event; nil for passages, muted props,
  story helper trees, `c<nn>e<nnn>` actors, a `#L` tree our player never used);
  `coop8_items_event_for(component) -> string|nil` (`ipick ...`; nil for each-own items per the current settings).
  New in coop8_check: `coop8_check_fix_props(component, field, value)` for `PropsConfigure` (via
  `get_PropsReference():get_propsOrder()`: `PropsSuccessGimmickSet(true)`, `PropsSetProgressGimmick(n)`,
  `PropsBreakSet(true, true, false, false)`) and `PhysicsRigidbody` (`setBreakImmediateFromOutSide()`).
- Protocol: the loser sends `wfix <key>`; the winner answers with its driver event for that object (sent as a normal
  event), or `wrec` when no driver claims it.

- [ ] **Step 1: Write `t_check_fix_loaded.lua`** (RED today): in A call the game directly, sending no event:
  break a crate (`PropsConfigure` broken via `PropsBreakSet`), unlock and open the iron door (`RequestStateChange`
  open), take the shells `SpawnInfo_ShotGun_Bullet_008` (the item spawn's own completion call used by coop8_items'
  apply). In B wait up to 20 s: crate broken, door open and unlocked, shells gone. Also a passage closet in A opened by
  its event: B's copy NOT fixed (skip list). PASS: `TCF PASS crate door shells, passage left`.
- [ ] **Step 2: Run** on the current build. Expected: `TCF FAIL` (B unchanged after 20 s).
- [ ] **Step 3: Implement** the three exports (each driver builds the text it already builds for its own sends;
  refactor that into the export and call it from the old place) and the `wfix` round trip; then the record write.
- [ ] **Step 4: Run.** Expected: `TCF PASS`. Then the door, prop and item suites:
  `python -I run_tests.py AB t_door_near t_door_noecho t_door_noecho_near t_prop_logic_rules t_drop_rules`. Expected: all PASS.

### Task 5: Fix unloaded objects through the stored record

**Files:**
- Modify: `coop8_check.lua`
- Create: `dev/bottest/snip/t_check_fix_stored.lua` (TCS); run_tests row `("t_check_fix_stored", "TCS", 60, None)`

**Interfaces:**
- Consumes: `wrec` (Task 3); census entries with `stored = true`.
- Produces: on a stored record that loses, set the winning fields on it (`set_field`, numbers as the field's type:
  `x + 0.0` for floats) and log `fixed ... (stored)`.

- [ ] **Step 1: Write `t_check_fix_stored.lua`:** B walks away (`B.warp` 128.83,-35.2,193.98 then wait until
  `sm81_015_WoodDoor_00_Door_Dynamic` is not loaded, `BOT_WALK.follow2 = false`); A opens and unlocks that door;
  wait up to 20 s for B's stored record to hold `FixedUntilPlayerApproachDoorStateHash` 3232296810 and `InnerLock`
  false; B warps back (116.64,-25.2,112.49); door's `DoorState` 3232296810. PASS: `TCS PASS stored then loaded open`.
- [ ] **Step 2: Run.** Expected: FAIL (record unchanged).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS.

### Task 6: Guards and the drop-in baseline

**Files:**
- Modify: `coop8_check.lua`; extend `t_check_rules.lua`; create `dev/bottest/snip/t_check_guards.lua` (TCG);
  run_tests row `("t_check_guards", "TCG", 50, None)`

**Interfaces:**
- Produces: `coop8_check_may_fix(entry, now, st) -> true | false, why` (pure; st = `{ story_same, same_chapter,
  near_ours, near_friend, interacting, scene, loading, menu, own_change_t, friend_change_t, fixes_last_s,
  fixed_count_60s }`), with why one of `story`, `chapter`, `near`, `busy`, `scene`, `load`, `menu`, `fresh`,
  `rate`, `fight`. A waiting fix stays in CK.diff and is re-checked each census. Baseline: when coop8_join says this
  game joined as a guest, the first full exchange runs with `ctx.baseline = true`; after it, false.

- [ ] **Step 1: Extend `t_check_rules.lua`** with may_fix cases: each why above from a st with only that condition
  set (10 cases), and an all-clear case [true]. Write `t_check_guards.lua`: B's player inside the iron door's box;
  A changes the door (no event); B's diff shows `wait near` for 15 s; B walks 6 m away; fixed within 10 s.
- [ ] **Step 2: Run both.** Expected: FAIL.
- [ ] **Step 3: Implement** may_fix and wire it before every fix (Tasks 4 and 5). Own/friend change times: our own
  census sees a record's hash change that no fix caused (own change); the friend's `wrec`/driver event time
  (friend change). Interaction/event/scene/load/menu from the existing helpers (`coop8_settled`, `coop8_event_running`,
  `coop8_cutscene_running`, `coop8_menu_game_screen`).
- [ ] **Step 4: Run.** Expected: `PASS 24 cases` and `TCG PASS waited near, fixed after`.

### Task 7: Setting, Session line and summary

**Files:**
- Modify: `coop8_menu.lua` (F9 Settings), `coop8_lobby.lua` (Session page line), `coop8_check.lua`
- Create: `dev/bottest/snip/t_check_menu.lua`; run_tests row `("t_check_menu", None, 0, None)`

**Interfaces:**
- Consumes: settings table `S` in coop8_menu.lua (saved to coop_settings.json); `coop8_check_diffs()`.
- Produces: `S.world_check` ("fix"|"report"|"off"); `coop8_check_mode()` reads it; Session line
  `World check: in step` / `World check: <n> fixed, <m> waiting` (counts since the session started); the 60 s summary
  log line.

- [ ] **Step 1: Write `t_check_menu.lua`:** the Settings row cycles Fix -> Report only -> Off -> Fix and saves;
  in Report only a differing record logs `-> report` and is not fixed; Off sends no `wsum`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** it and the menu suites (`t_menu_*`, `t_pausemenu_input.py`). Expected: PASS.

### Task 8: Soak, cost, docs

**Files:**
- Create: `dev/bottest/t_check_soak.py`
- Modify: `SYNC_STATUS.md` (CRLF: a "World check" row), `README.md` (one line under "If something's wrong": the
  `[coop8_check]` lines), `dev/build_zip.py` only if coop8_check.lua isn't picked up (it ships: autorun/*.lua).

- [ ] **Step 1: Write `t_check_soak.py`:** both bots walk the village 10 min (the existing bot walker), opening doors
  and drawers; read both logs' `[coop8_check]` lines; PASS when no record was fixed 3 times, no Lua errors, worst
  census frame under 0.3 ms, check traffic under 20 KB/min.
- [ ] **Step 2: Run** `python -I t_check_soak.py > results/check_soak.txt` (background). Expected: PASS.
- [ ] **Step 3: Full suite** `python -I run_tests.py B` and A's third-person tests. Expected: no new failures against
  the v0.5.9 run (102/120, 17 skips).
- [ ] **Step 4: Docs:** SYNC_STATUS row (what, how, tests); README line. List all changed files for the owner's
  release commit.
