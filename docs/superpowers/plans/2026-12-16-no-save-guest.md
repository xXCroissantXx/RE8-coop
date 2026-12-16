# Guest With No Save Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A guest whose game has no save at all joins the host's world, plays, restarts and saves there like any other guest.

**Architecture:** One question, `coop8_coopsave_none()`, answers "has this player no saves?" from three sources and is the only
way into the new paths. Where it says yes, the host's world is loaded with the game's own `requestLoadGameJump(false)`, without
`StartLoad` (which reads a save) before it. The existing swap in `PreApplySaveData` fills the empty list. No network change:
only the guest needs the new version. No new script file, so the installers' lists stay as they are.

**Tech Stack:** REFramework Lua (RE8), C# plugin `CoopNet.cs`; bot harness in `dev/bottest` (Python; Lua tests in
`snip/t_*.lua`, run by `run_tests.py`; two-bot tests use `hwlib.py`).

**Spec:** `docs/superpowers/specs/2026-12-16-no-save-guest-design.md` (approved 2026-12-16).

**Measured on the bots, 2026-12-16:**
- `requestLoadGameJump(false)` alone, from the main menu and from the game over screen: `PreApplySaveData` and `ApplySaveData`
  run with an empty `SaveList`; the swap puts the host's 848 records in; in play 11 to 12 s later.
- `GUIGameOver.onRestart`, `GUICh10GameOver.onRestart`, `GUIPauseMenu.onRestartDecide`: all return void, so they can be skipped.
- `findSaveFileDetailTbl(n)` is nil for an unused slot; the used ones are there on the mod's first frame. `get_SaveState()` is 1
  when idle.
- Save files in `remote/win64_save`: `data000.bin`, `data001Slot.bin`...; `data00-1.bin` is the system save.
- `app.GameRecordManager.SaveData`: lists `ItemUnits`, `EnemyUnits`, `DependDLCUnits`, `UnlockWorks`; `PlayUnit` has
  `Difficulty`, `CountOfDead`, `UsedMoney`, `CountOfGameClears`, `CountOfCompound`, `FastClearTimes` (list).
  `app.TutorialManager.SaveData`: list `datas`. Emptied in place they are taken; objects made by us are not.

## Global Constraints

- Test only on the bot copies (A = `C:\RE8-coop-test2`, guest; B = `C:\RE8-coop-test`, host). They share the owner's Steam
  saves: `dev/coop8_saveguard.lua` stays on, and `hwlib.saves()` must be the same at each test's end.
- Never press a save screen's confirm (3786011693) in a bot. Never delete, move or rename a save to make "no saves".
- No commit, tag, push, release or install without the owner's yes: each task ends with its files listed, not committed.
- Never skip `StartSave` or `StartLoad` (they return objects).
- World snapshots only in `UpdateBehavior`; bag changes only in `coop8_bag_jobs`. Read game lists through `coop8_elements`.
- A changed hook needs a bot restart: hooks go in once per game process.
- LF line endings; CRLF for `SYNC_STATUS.md`. CoopNet's `Version` stays `0.80`.
- "No saves" needs three yeses. One no or one "don't know": today's way.
- Player texts, exact: "Getting <host>'s world..." / "Loading <host>'s world..." / "Couldn't get <host>'s world: <why>. Try joining
  again." / "Couldn't load <host>'s world. Quit to the main menu and join again." (a Restart) / "Couldn't load <host>'s world. Close the
  game and join again." (a load that went wrong) / arrival as today: "You're in <host>'s world.
  Save at a typewriter to keep your progress."

## Review Focus

1. A guest *with* saves whose list, menu or save folder can't be read for a moment: must get today's way, never the new one.
   (Task 1)
2. A world that can't be used after the jump has begun: there is no own save to fall back to, so the game would load nothing.
   Expected: checked before the jump; if it still fails, back to the main menu with a message. (Task 2)
3. Dying right after "Reset scripts", with no copy of the world in memory: Restart must ask the host again, not load an empty
   game. (Task 4)
4. The first typewriter save: it must be let through, and from then on every path is the ordinary one (list, Restart,
   Continue). (Task 5)
5. An old `coop8_kit.txt` from a deleted game: its Lei and weapons must not replace the host's copy. (Task 2)

---

### Task 1: Has this player no saves?

**Files:**
- Modify: `reframework/plugins/source/CoopNet.cs` (`Steam`/`BackupSaves` area, `WriteStatus`)
- Modify: `reframework/autorun/coop8_coopsave.lua:98-112`, `reframework/autorun/coop8_lobby.lua:602-609`
- Test: `dev/bottest/snip/t_nosave_rules.lua` (new), `dev/bottest/snip/ns_hide.lua` (new), `dev/bottest/run_tests.py`

**Interfaces:**
- Produces: `coop8_coopsave_none_rule(a) -> boolean, why` (pure; `a = { used = int|nil, idle = bool|nil, menu = bool|nil, disk = int|nil }`);
  `coop8_coopsave_none() -> boolean`; `coop8_coopsave_stamps()` gives `{}` when `none()` is true;
  `coop8_lobby_menu_save() -> true|false|nil`; status line `saveFiles=<n>` or `saveFiles=-`.

- [ ] **Step 1: Find out what the game's own no-save menu looks like.** `snip/ns_hide.lua`: a post-hook on
  `SaveService.findSaveFileDetailTbl` that returns nil for slots 0 to 20 while `NS_HIDE` is true (reads only). On A: `NS_HIDE =
  true`, to the main menu, list `getMenuType(i)` for each line. Expected: no Continue (3262971958), New Game (3589534347) there.
  Write down whether Load Game (1897732989) is gone too. If the game keeps it, the menu rule below looks at Continue only. If
  the hook doesn't reach the game's own menu, try `getSaveFileDetailTbl` and `isUseSlot`; failing that, use `MAKE_NOSAVE` from
  `t_nosave.py`.
- [ ] **Step 2: Write the failing test** `t_nosave_rules.lua`:

```lua
local yes = { used = 0, idle = true, menu = false, disk = 0 }
check("all three say none", rule(yes), true)
for k, bad in pairs({ used = 1, idle = false, menu = true, disk = 1 }) do check(k .. " says there is one", rule(with(yes, k, bad)), false) end
for _, k in ipairs({ "used", "idle", "menu", "disk" }) do check(k .. " not known", rule(with(yes, k, nil)), false) end
-- live, in a copy with saves
check("this copy has saves", coop8_coopsave_none(), false)
check("its slots are read", next(coop8_coopsave_stamps()) ~= nil, true)
```

- [ ] **Step 3: Run it.** `python -I run_tests.py B t_nosave_rules`. Expected: FAIL, `coop8_coopsave_none_rule` missing.
- [ ] **Step 4: CoopNet.** `static string SaveFiles()`: the `.bin` files in `remote/win64_save` other than `data00-1.bin`,
  counted; `-` when Steam isn't ready, the folder can't be read, or `data00-1.bin` isn't there (then it isn't surely the right
  folder). Looked at once every 2 s at most. `WriteStatus` adds `saveFiles=`.
- [ ] **Step 5: The menu's answer.** `coop8_lobby_menu_save()`: while the main menu is drawn and its list holds New Game, whether
  it holds Continue (or Load Game, see step 1); kept in `coop8_menu_save_seen` for when the menu is gone; nil before that.
- [ ] **Step 6: `coop8_coopsave_none()`** puts the three together. It logs the four raw answers when they change, so a friend's
  log shows why. `stamps()` ends in `next(out) ~= nil and out or (coop8_coopsave_none() and {} or nil)`, with the table read in
  a function of its own so that the two don't call each other.
- [ ] **Step 7: Run again**, plus `t_coopsave_rules t_coopsave_state t_coopsave_write t_coopsave_menu`. Expected: all PASS.
  `coopnet_status.txt` in both copies: `saveFiles=5`.

### Task 2: The host's world with nothing underneath

**Files:**
- Modify: `reframework/autorun/coop8_hostworld.lua` (swap 590-655, `on_load` 657-680, arm 682-697)
- Test: `dev/bottest/snip/t_nosave_swap.lua` (new), `dev/bottest/run_tests.py`

**Interfaces:**
- Consumes: `coop8_coopsave_none()`.
- Produces: `coop8_hostworld_fresh(record)` (empties statistics or tutorials in place; anything else is left alone);
  `coop8_hostworld_check() -> true | false, why` (the world in `W.text` can be read whole and has what it can't do without);
  `coop8_hostworld_load_bare(tps) -> boolean` (checks, arms with `W.bare = true`, sets the view, jumps on the next
  `UpdateBehavior`). `coop8_hostworld_brings()` is true for a bare load too.

- [ ] **Step 1: Write the failing test** (in `UpdateBehavior`, on records from `coop8_hostworld_snapshot()` read back from their
  text, never the live ones):

```lua
check("statistics: lists empty", counts(fresh(rec), "ItemUnits", "EnemyUnits", "DependDLCUnits", "UnlockWorks"), "0 0 0 0")
check("  counts 0", unit.CountOfDead + unit.UsedMoney + unit.CountOfGameClears + unit.CountOfCompound, 0)
check("  the difficulty stays", unit.Difficulty, difficulty_before)
check("tutorials: empty", count(fresh(tut), "datas"), 0)
check("the inventory isn't touched", text_of(fresh(inv)), inv_before)
check("a whole world", coop8_hostworld_check(), true)
check("a cut one", (check_of(text:sub(1, #text // 2))), false)
check("none here", (check_of(nil)), false)
check("a bare load brings our things: none put over them", (function() W.arm_t, W.bare, W.mine = os.clock(), true, nil return coop8_hostworld_brings() end)(), true)
```

- [ ] **Step 2: Run it.** Expected: FAIL, `coop8_hostworld_fresh` missing.
- [ ] **Step 3: Implement.** `swap()` calls `coop8_hostworld_fresh` on the host's two records when there are no own records at
  all. `W.bare` is cleared with `W.arm_t`.
- [ ] **Step 4: A bare load whose swap fails.** `on_load`: with `W.bare`, no `own_loaded()`. The message "Couldn't load <host>'s
  world. Quit to the main menu and join again." and `requestMainMenuJump(false)` on a later `UpdateBehavior`, once no
  transition runs. Try it on A with `coop8_hostworld_refill` made to fail. Expected: the main menu within 60 s, no crash, nothing
  written. If the game can't get out of an empty load that way, ledger it and find one that does before going on.
- [ ] **Step 5: Run again**, plus `t_hostworld_rules t_hostworld_copy t_coopsave_kit`. Expected: all PASS.

### Task 3: Joining from the main menu

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua` (`guest_continue` 635-660, `start_as_guest` 803-820, `guest_step` 860-900)
- Test: `dev/bottest/snip/t_nosave_start.lua` (new), `dev/bottest/run_tests.py`

**Interfaces:**
- Consumes: `coop8_coopsave_none()`, `coop8_hostworld_load_bare(tps)`.
- Produces: `coop8_lobby_guest_way(kind, has_save, none) -> "new" | "ask_new" | "continue" | "bare" | "ask"` (pure).

- [ ] **Step 1: Write the failing test:**

```lua
check("new, no save", way("new", false, true), "new")
check("new, a save", way("new", true, false), "ask_new")
check("playing, a save", way("continue", true, false), "continue")
check("playing, surely none", way("continue", false, true), "bare")
check("playing, not sure", way("continue", false, false), "ask")
check("a save wins", way("continue", true, true), "continue")
```

- [ ] **Step 2: Run it.** Expected: FAIL, `coop8_lobby_guest_way` missing.
- [ ] **Step 3: Implement.** "bare" asks for the host's world as `guest_continue` does, whatever F9's Joining says (there is no own
  save to load), then `coop8_hostworld_load_bare(tps_now())`. No world: "Couldn't get <host>'s world: <why>. Leave the session and join again."
  and stay at the menu. `guest_step`'s "didn't start" text doesn't mention Continue for such a guest.
- [ ] **Step 4: Run again**, plus the suite's `t_lobby*` tests. Expected: all PASS.

### Task 4: Restart, and joining in play

**Files:**
- Modify: `reframework/autorun/coop8_hostworld.lua` (`start_load` 703-718, `load_step` 719-738, `coop8_hostworld_on_retry` and its
  hooks 830-890)
- Test: `dev/bottest/snip/t_nosave_retry.lua` (new), `dev/bottest/run_tests.py`

**Interfaces:**
- Consumes: `coop8_coopsave_none()`, `coop8_hostworld_load_bare(tps)`.
- Produces: `coop8_hostworld_retry_way(borrowed, none, world) -> "game" | "bare" | "ask"` (pure); `coop8_hostworld_on_retry()` returns
  true when the game's own Restart is to be skipped.

- [ ] **Step 1: Write the failing test:**

```lua
check("our own game", way(false, true, true), "game")
check("a save on disk", way(true, false, true), "game")
check("none, the world is here", way(true, true, true), "bare")
check("none, no world here", way(true, true, false), "ask")
```

- [ ] **Step 2: Run it.** Expected: FAIL, `coop8_hostworld_retry_way` missing.
- [ ] **Step 3: Implement.** The four Restart hooks return `SKIP_ORIGINAL` when `on_retry()` is true. The jump comes on the next
  `UpdateBehavior`, not inside the hook: `coop8_kit.lua`'s own hook on the same method has to note the Restart first. "ask": the
  host is asked, then "bare"; no answer: "Couldn't load <host>'s world. Quit to the main menu and join again."
  A Restart brings the things in `W.mine`, as today.
- [ ] **Step 4: Joining in play.** `start_load()`: with `none()`, capture our things and `load_bare`, no `StartLoadAuto`. The line
  "You need a save of your own first" stays for a save that can't be read.
- [ ] **Step 5: Restart both copies, run again.** Expected: all PASS.

### Task 5: All of it on two copies, and the notes

**Files:**
- Create: `dev/bottest/t_nosave_join.py`
- Modify: `README.md:85`, `SYNC_STATUS.md` (CRLF), `dev/bottest/run_tests.py`

**Interfaces:**
- Consumes: everything above, `snip/ns_hide.lua`, `hwlib.py`, `t_hostworld_menu_lib.py`.

- [ ] **Step 1: Write `t_nosave_join.py`** (A: `NS_HIDE` on, `saveFiles` stood in as 0; writing blocked). Checks, each by name:
  1. `none()` is true on A, false on B.
  2. Join from the menu in first person, then in third: in play, `borrowed`, role guest, within 6 m of the host, the view right.
  3. Lei and bag as the host's (A's `coop8_kit.txt` says another sum beforehand), 0 unlocks, 848 records, one statistics record.
  4. Host in a scene, and no answer: the exact text, still at the main menu, a later join works.
  5. Before any save: a death and Restart, then the pause menu's Restart: back in the host's world each time, with the Lei A had.
  6. Restart with `W.text` taken away: the host is asked, back in its world.
  7. A typewriter save to slot 5: `coop8_coopsave_may_write(5)` true; slot 0 and a checkpoint before it: not written.
  8. With slot 5 stood in as saved (list and table): `none()` false, Restart goes to slot 5.
  9. Joining in play with no save: A keeps its own Lei.
  10. `saves()` unchanged; no `[coop8_...] ... error` in either log.
- [ ] **Step 2: Run it.** Expected: all PASS.
- [ ] **Step 3: Guests with saves:** `t_hostworld_menu.py`, `t_hostworld_menu.py tps`, `t_hostworld_play.py`, `t_coopsave_play.py`.
  Expected: 16/16, 16/16, 26/26, 23/23.
- [ ] **Step 4: The full suite** on freshly started copies (`start_pair.py --down`, then `start_nokeys.py B --slot=3` and `A --slot=3`).
  Expected: 0 fail, saves unchanged.
- [ ] **Step 5: Notes.** README: joining needs no save any more. SYNC_STATUS: what was measured, how "no saves" is decided, and
  that no account really without saves has been tried.

### After the tasks

One fresh reviewer for all of it, then fixes. Then ask the owner about the commit. The package, release, main and install come
later, each with its own yes.
