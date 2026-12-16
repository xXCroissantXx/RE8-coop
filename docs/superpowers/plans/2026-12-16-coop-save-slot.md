# Co-op Save Slot Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A guest keeps their co-op progress in one of the game's own save slots, and none of their own saves is ever
written over by the host's world.

**Architecture:** One new script, `reframework/autorun/coop8_coopsave.lua`, holds the list of co-op saves, the rules, and
the state "we're in a co-op save". The existing hook on `SaveViaStart` in `coop8_hostworld.lua` asks it whether a write
may go on. Two pre-hooks change a slot number (never skip): `StartSave` sends autosaves to the co-op save, `StartLoad`
sends one load to a chosen slot. `coop8_kit.lua` keeps one record per co-op save. No network change: only the guest
needs the new version.

**Tech Stack:** REFramework Lua (RE8); bot harness in `dev/bottest` (Python; Lua tests in `snip/t_*.lua`, run by
`run_tests.py`; two-bot tests use `hwlib.py`).

**Spec:** `docs/superpowers/specs/2026-12-16-coop-save-slot-design.md` (approved 2026-12-16).

**Measured on bot B, 2026-12-16** (`snip/sv_*.lua`, `sv_continue.py`):
- Game slot type `2404115129`. `StartSave(obj, type, slot, new, inherit)` and `StartLoad(obj, type, slot, inherit)`: type is
  `args[4]`, slot is `args[5]`. `args[5] = sdk.to_ptr(n)` in a `StartLoad` pre-hook loaded slot n; `StartSave` is untried.
- The main menu's Continue calls `StartLoad` with slot -1 (the newest save). `useContinueSlotNumber` only returned 0.
- `SaveViaStart`: `args[3]` has the field `SlotNo`; `args[4]` is an `app.SaveDataGameSlot` for a game slot.
- After a load, `SaveLoadManager`'s field `<slotIndex>k__BackingField` is the slot really loaded, also after a -1.
- `SaveService.findSaveFileDetailTbl(n)`: nil or `get_EmptyData()` true = empty; `get_LastUpdateTimeStamp()` is an integer.

## Global Constraints

- Test only on the bot copies (A = `C:\RE8-coop-test2`, guest; B = `C:\RE8-coop-test`, host). They share the owner's Steam
  saves: `dev/coop8_saveguard.lua` stays on in every task but Task 8, and `hwlib.saves()` must be the same at each test's end.
- Never press a save screen's confirm (3786011693) in a bot.
- No commit, tag, push, release or install without the owner's yes: each task ends with its files listed, not committed.
- Never skip `StartSave` or `StartLoad` (they return objects). Skipping `SaveViaStart` (void) is safe.
- World snapshots only in `UpdateBehavior`; bag changes only in `coop8_bag_jobs`.
- Endings: LF for the Lua scripts, snips, README and `run_tests.py`; CRLF for `SYNC_STATUS.md` and `start_pair.py`. Check
  `install-village-coop.ps1` before editing. Keep each file's own.
- Player texts, exact: "You're in <host>'s world. Save at a typewriter to keep your progress." / "Slot <n> is your own save.
  Pick an empty slot." / "No empty slot left: your progress here can't be saved." / "Co-op progress saved in slot <n>. Checkpoints
  save there too." / "<host>'s world is behind your co-op save: checkpoints aren't saved. A typewriter still saves."
- When anything needed for a decision is unknown, the answer is: don't write.
- Not in this version: parties of 3-4, the DLC, a guest with no save, moving items between saves.

## Review Focus

1. **"Reset scripts" (or a script error) in the host's world:** the state must survive, or the next autosave writes the
   host's world over the guest's own autosave. Task 2, `t_coopsave_state` case "reset".
2. **The player saves their own game over a co-op slot, or deletes it:** it is theirs from then on. Task 1 case "stamp moved".
3. **Joining in play from the own game while a co-op save exists:** the own items must not get into the co-op save. Task 5,
   `t_coopsave_play.py` case "join in play".
4. **Two hosts:** host 2's world never goes into host 1's co-op save. Task 1 case "another host".
5. **A write that fails or is refused by the disk:** the slot isn't listed and nobody is told it was saved. Task 3 case
   "write didn't happen".

---

### Task 1: The list and the rules

**Files:** Create `reframework/autorun/coop8_coopsave.lua`, `dev/bottest/snip/t_coopsave_rules.lua`. Modify both installers'
file lists, `dev/bottest/start_pair.py` (the list in `prepare`), `dev/bottest/run_tests.py` (`TESTS`).

**Interfaces (produces; all pure, no game call):**
- `coop8_coopsave_parse(text) -> { [slot] = { host=string, stamp=integer, chapter=string, step=integer } }`, `{}` if unreadable
- `coop8_coopsave_write_list(list) -> text`. First line `coopsaves 1`, then `slot <n> stamp <i> step <n> chapter <c> host <key>`
- `coop8_coopsave_listed(list, slot, stamp) -> entry or nil` (nil when the stamp differs or is nil)
- `coop8_coopsave_pick(list, stamps, host) -> slot or nil`: that host's listed slot with the newest stamp
- `coop8_coopsave_own(list, stamps) -> slot or nil`: the newest used slot that isn't listed (0 to 20)
- `coop8_coopsave_behind(world, entry) -> boolean`; both `{ chapter, step }`. Uses `coop8_chapter_rank`
- `coop8_coopsave_gate(s) -> true`, or `false, why`. `s = { coop=bool, slot=int, used=bool|nil, entry=entry|nil, host=string,
  auto=bool, behind=bool }`; `why` is `"none"`, `"own"`, `"host"`, `"behind"` or `"unknown"`

- [ ] **Step 1: Write the failing test** `t_coopsave_rules.lua`, in the style of `t_hostworld_rules.lua` (`check(what, got, want)`), with:

```lua
local E = { host = "h1", stamp = 50, chapter = "Chapter2_2", step = 300 }
-- gate
g({ coop = false, slot = 0, used = true })                                       --> true          an ordinary save, as ever
g({ coop = true, slot = 0, used = true, auto = true })                           --> false "none"  never the own autosave
g({ coop = true, slot = 3, used = true, host = "h1" })                           --> false "own"
g({ coop = true, slot = 5, used = false, host = "h1" })                          --> true
g({ coop = true, slot = 7, used = true, entry = E, host = "h1" })                --> true
g({ coop = true, slot = 7, used = true, entry = E, host = "h2" })                --> false "host"  another host
g({ coop = true, slot = 7, used = true, entry = E, host = "h1", auto = true, behind = true })  --> false "behind"
g({ coop = true, slot = 7, used = true, entry = E, host = "h1", auto = false, behind = true }) --> true
g({ coop = true, slot = 5, used = nil, host = "h1" })                            --> false "unknown"
g({ coop = true, slot = 21, used = false, host = "h1" }), slot = -1, slot = nil  --> false "unknown"
-- list
listed({ [7] = E }, 7, 50) --> E;  listed({ [7] = E }, 7, 51) --> nil ("stamp moved");  listed({ [7] = E }, 7, nil) --> nil
parse(write_list({ [7] = E })) gives E back;  parse(nil), parse("junk"), parse("coopsaves 2\n...") --> {}
pick({ [7] = E, [9] = { host = "h1", stamp = 60 } }, { [7] = 50, [9] = 60 }, "h1") --> 9;  "h2" --> nil
own({ [7] = E }, { [0] = 40, [3] = 45, [7] = 50 }) --> 3;  own({}, {}) --> nil
-- behind
same chapter, step 200 --> true;  step 300 --> false;  Chapter2_1 --> true;  Chapter2_4 --> false;  chapter or step nil --> true
```

- [ ] **Step 2:** `python -I start_nokeys.py B --slot=3`, then `python -I run_tests.py B t_coopsave_rules`. Expected: FAIL, rules missing.
- [ ] **Step 3:** Implement the functions. Add the file to the four lists.
- [ ] **Step 4:** Run it again. Expected: PASS. Also `python -I dev/test_installers.py win` and `lin`: all pass.

### Task 2: The state, kept over a script reset

**Files:** Modify `coop8_coopsave.lua`, `coop8_hostworld.lua` (`set_borrowed`, `on_load`, `coop8_hostworld_on_other_start`).
Create `snip/t_coopsave_state.lua`.

**Interfaces (produces):**
- `coop8_coopsave = { coop, host, slot, alone }`: `coop` true in the host's world or a co-op save; `alone` true for the save
- `coop8_coopsave_enter(host, slot, alone)`, `coop8_coopsave_leave(why)`
- `coop8_coopsave_host() -> string`: the session owner's id from `coop8_session()`, `"direct"` with no session
- `coop8_coopsave_stamps() -> { [slot] = stamp }` for used slots 0-20, or nil when the table can't be read. Tests replace it.
- State file `coop8_coopsave_now.txt`: `coop <slot|-> <alone 0/1> <host>` or `own`

- [ ] **Step 1: Failing test** `t_coopsave_state`: enter("h1", 7, true) → state and file say so; the script run again from its
  file ("reset") → still in slot 7; `set_borrowed(true)` for host h1 with slot 7 listed → `slot == 7, alone == false`; with
  none listed → `slot == nil`; leave → file `own`, `coop == false`; stamps nil → no slot counts as listed.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement. In `on_load`'s "own" branch, read `<slotIndex>k__BackingField` (log it: check it is already right at
  `PreApplySaveData`, else take the slot noted by `StartLoad`, with -1 as the newest stamp). Listed → `enter(entry.host, slot, true)`,
  else `leave`. The main menu, a new game and the DLC's loads → `leave`.
- [ ] **Step 4:** Run `t_coopsave_state`, `t_hostworld_rules`, `t_hostworld_join`. Expected: PASS.

### Task 3: Writing: the gate, autosaves and the list

**Files:** Modify `coop8_hostworld.lua` (the `SaveViaStart` hook; `borrowed_step`'s landing text), `coop8_coopsave.lua`.
Create `snip/t_coopsave_write.lua`.

**Interfaces:**
- Consumes Tasks 1 and 2.
- Produces `coop8_coopsave_may_write(slot) -> boolean` (builds `s`, calls the gate, logs and says why not);
  `coop8_coopsave_to_slot(slot) -> slot` (StartSave: 0 becomes the co-op save's, and notes `auto`);
  `coop8_coopsave_wrote(slot, before, after)` (lists the slot when its stamp moved, with
  `coop8_current_chapter()` and that chapter's `_Main` flow number, read as `coop8_story.lua` does).

- [ ] **Step 1: Failing test** `t_coopsave_write`, with `StartSaveAuto(nil)` called in `UpdateBehavior` and the save guard on. It counts
  what reaches `SaveViaStart`:
  - host's world, no co-op save → slot 0 asked, refused "none"
  - host's world, slot 7 listed (stamps replaced) → `SlotNo` 7, let through by our gate
  - the same, host behind → refused, the "behind" text said once
  - slot 3 (own) asked with `StartSaveAuto(nil, 3, false)` → refused, "Slot 3 is your own save. Pick an empty slot."
  - own game → slot 0, let through, nothing changed
  - "write didn't happen": stamps the same 10 s later → not listed, nothing said
  - stamps moved → listed, "Co-op progress saved in slot 5. Checkpoints save there too."
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement. The `StartSave` pre-hook sets `args[5] = sdk.to_ptr(slot)`, only for type 2404115129. The gate also runs
  with the state file saying `coop` and the script broken: if `coop8_coopsave_may_write` is missing or errors, a game slot is
  skipped while `W.borrowed`. On landing, send `coop8_net_command("backup coop")`.
- [ ] **Step 4:** Run. Expected: PASS, and `hwlib.saves()` unchanged.

### Task 4: The typewriter

**Files:** Modify `coop8_hostworld.lua` (the `InteractManualSave` hook), `coop8_coopsave.lua`. Create `dev/bottest/t_coopsave_typewriter.py`.

- [ ] **Step 1: Failing test:** bot A in the host's world, `OnSuccessInteract` on a typewriter: `GUISaveLoad` is drawn. Then, with both
  blocks on, the open `app.SlotSaveFlow` gets `SelectSlotNumer` 3 and `execute()` is called from code: nothing reaches
  `SaveViaStart`, the "own save" text is said, and the flow ends with the player able to walk. With slot 5: `SaveViaStart` gets 5.
  With all 20 used (stamps replaced): "No empty slot left...". Last, the screen is closed by `leaveExclusive` and `DrawSelf` false.
- [ ] **Step 2:** Run. Expected: FAIL (the typewriter doesn't open).
- [ ] **Step 3:** Open the typewriter in the host's world. Pre-hook on `SlotSaveFlow.execute` (void): for a slot the gate refuses, say
  why, set `Cancel` true and skip. If the flow doesn't end cleanly that way, let it run, keep the `SaveViaStart` gate as the
  block, and say the refusal after the game's own "saved" message.
- [ ] **Step 4:** Run. Expected: PASS.

### Task 5: Loading and joining

**Files:** Modify `coop8_coopsave.lua`, `coop8_lobby.lua` (`guest_continue`, `coop8_lobby_root_page`), `coop8_hostworld.lua`
(`start_load`, `coop8_hostworld_at_load`, `host_step`'s own copy). Create `dev/bottest/t_coopsave_play.py`, `snip/t_coopsave_menu.lua`.

**Interfaces (produces):** `coop8_coopsave_load_next(slot)`: the next `StartLoad` of a game slot goes there, once, within 120 s;
`coop8_coopsave_menu_line() -> line or nil`: label "Continue co-op game", value "Slot <n>", hint "Your co-op save with <host>."

- [ ] **Step 1: Failing tests.** `t_coopsave_menu`: the line is there only at the main menu with a listed save; the newest is
  offered. `t_coopsave_play.py` (slot 4, the castle, stands in as the co-op save by replacing the list):
  - join from the menu → Continue loads slot 4, then the host's world goes in, with slot 4's Lei and weapons
  - "join in play" from the own game → the same items, not the own game's
  - Joining on "My own save", newest save is the co-op one → the newest own slot loads
  - "Continue co-op game" with no host → at slot 4's place, `alone` true, an autosave is aimed at slot 4
  - Restart there → back in the co-op world, not the own autosave
  - the game's own Continue → its newest save, and the state matches that slot
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement. Joining picks `pick(list, stamps, host)`, else `own(list, stamps)`, else leaves -1. For Restart alone in a co-op
  save, a copy of the world is taken once settled and at each checkpoint (`W.want = { own = true }`), and
  `coop8_hostworld_at_load` also swaps for `s.coop_alone` with a Restart mark.
- [ ] **Step 4:** Run both, then `t_hostworld_menu.py` and `t_hostworld_play.py`. Expected: all PASS.

### Task 6: Lei, weapons and upgrades

**Files:** Modify `coop8_kit.lua` (`FILE`, `save_rec`, `coop8_kit_on_new_player`, `step`). Create `snip/t_coopsave_kit.lua`.

**Interfaces (produces):** `coop8_coopsave_kit() -> "own" | slot | nil` (nil: host's world, no co-op save yet). Files:
`coop8_kit.txt` for the own game as today, `coop8_kit_slot<n>.txt` for a co-op save.

- [ ] **Step 1: Failing test:** own record 1000 Lei, slot 7's 5000. Into slot 7 → 5000 put back, and Lei earned changes only slot
  7's file. Back to the own game → 1000. nil → neither file changes, and the own record is put back on arrival as today. The first
  typewriter save → slot 5's file starts from the bag as it is.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement: the record is written out and read again whenever the answer changes, and a slot that leaves the list
  has its file emptied.
- [ ] **Step 4:** Run `t_coopsave_kit` and `t_kit_rules`. Expected: PASS.

### Task 7: Whole check, notes

**Files:** `README.md` (the "isn't saved while you're there" part), `SYNC_STATUS.md`, `dev/release_notes_v0.5.12.md`.

- [ ] **Step 1:** A soak: both bots linked, 20 rounds of join, checkpoint, Restart, own save. Every slot number that reached
  `SaveViaStart` and passed our gate was 4 (the stand-in) in co-op and 0 in the own game. Saves unchanged, no crash.
- [ ] **Step 2:** The full suite on B after a restart of both copies. Expected: no new FAIL against the last run (`t_door_push` and
  `t_lockin` are known to fail now and then).
- [ ] **Step 3:** Write the notes: what the guest does, that only the guest needs the update, that it's tested with bots only.

### Task 8: One real save (STOP: needs the owner's yes right before)

**Files:** Create `dev/bottest/t_coopsave_real.py`.

- [ ] **Step 1:** Ask the owner, saying: all saves are copied first, one test copy writes slot 20 only, then slot 20 is deleted; Steam
  Cloud may hold it for a while. Don't go on without a yes. Not if slot 20 is used, or the owner's game is running.
- [ ] **Step 2:** Copy the save folder to the scratchpad and check the copy's hashes. In bot A only, replace the guard by one that
  lets `SaveViaStart` through for `SlotNo` 20 alone. Every other slot and the system save are still skipped there. First show
  with bot A's own log that slots 0 and 3 and the system save are refused by it.
- [ ] **Step 3:** In the host's world, save to 20. Expected: one new file, slot 20 listed, every other file the same hash.
- [ ] **Step 4:** Restart bot A and "Continue co-op game": at the same place, story step, Lei and weapons, with no host. Then take the mod's
  scripts (not the save guard) out of bot A's `autorun` and load slot 20 from code. Expected: it loads as a plain save.
- [ ] **Step 5:** Delete slot 20's file and put bot A back. Expected: the original files, all hashes the same; the normal guard on.

### After the tasks

One fresh reviewer for all of it, then fixes. Then ask the owner about the commit, and later and separately about the v0.5.12
packages, release, main and install.
