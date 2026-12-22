# The Mercenaries in co-op: implementation plan

> Executed natively (superpowers:executing-plans), as the lobby was. This copy is not a git repository: instead of commits,
> a dated tgz in ../work-backups after each task.

**Goal:** friends in a lobby play one Mercenaries stage as one team: same enemies, one clock, one score.
**Architecture:** one new script, `reframework/autorun/coop8_mercs.lua`, with pure rules first and the game's side after. It follows
the host's start the way coop8_rose.lua does, and hooks the mode's own calls (area change, restart, quit, load, death).
Story scripts stand aside through one question, `coop8_mercs_here()`, in coop8_a_slots.lua (loaded first).
**Spec:** docs/superpowers/specs/2026-12-22-mercenaries-design.md

## Global constraints
- The story is untouched: each new rule asks `coop8_mercs_here()` first.
- Only the game's own answer (`app.DLCManager`, coop8_rose_owned) says whether the expansion is there.
- The mod writes no save. Test games keep the save guard on.
- Never call anything on a kept object without coop8_alive; read managers fresh through `MercenariesUtility.get_Cache*`.

## Measured facts the tasks use
- `requestTransitionArea` (stage controller) is the one call for leaving: flow 17 = shop, 1 = fighting. From 1: End card, score,
  Area Results (flow 7, `GUIRogueFloorResult.onNext`), next floor. `onInteractedGoal` comes before it and stops the clock.
- A death calls `HandlerManager.onPlayerDieHandler`, which stops the clock and ends the run.
- Time up: flow 14, `onTimeupHandler`. `setTime` also stops the clock and changes the limit (not usable for small corrections).
- `requestLoad(index)` is called when a character is confirmed. `GUIName.RogueCharacterSelectHash` + `createGUI` +
  `openCharacterSelect{selectStage}` opens the game's own character screen, for a locked stage too.
- `GUIRogueTitle` stays drawn after a scripted start until `requestDestroy`.
- Time orb = `app.TimeAdditionItem`, ability orb = `app.MercenariesAbilityItemController`, both `MercenariesExtraItemBase.onBreak`.

## As built, where it differs from the plan
- One line form, `merc <word> <run> <floor> [<value>]`: in, coming, out, home, exit, goal, clock, orb, over, restart, quit.
- Restart and quit go through `MercenariesStageController.onRestertStage` / `onQuitTitle`, as the game's menus do (asking the flow
  straight away kept the old score and could hang the next load). A guest at the result screen goes through that screen's own button.
- Screens (the mode's title and stage list, the shop, an ability to choose, the pause menu) are closed with their order's `hide`.
- A player's death there never reaches canDie/doDie: `DamageController.checkEvaluationList` is hooked, only in the mode.
- Back on the character screen: you stay at the mode's menu and are asked again at the host's next stage.

## Lines between the games (as planned)
`lobbystart merc <stage index> <stamp> <anyway>`; `mexit <run> <floor>` (at the shop's exit); `mgo <run> <floor>` (host: all go);
`mgoal <run> <floor>` (area finished); `mclock <run> <floor> <seconds>` (host, each second); `mtime <run> <floor> <seconds>` (a time orb);
`mover <run> <floor>` (time up); `mrestart <run>`; `mquit <run>`. `<run>` = the start's stamp: a line of another run or floor is ignored.

## Review focus
1. A friend leaves, or their game closes, while everyone waits at the shop's exit: the others go on.
2. Both players finish the area, or run out of time, in the same moment: one area change each, never two.
3. A line from the last run arrives after a restart: ignored.
4. One player is down when the other finishes the area: they are up and go along.
5. A friend backs out of the character screen: they stay in the mode's menu and can still come along, nobody hangs.

## Tasks
Each: failing test, code, passing test, then the tests of the neighbours it touches.

1. **Where are we** - `coop8_mercs_here()`, `coop8_mercs_menu()` in coop8_a_slots.lua; world check, host's world, co-op save, kept
   Lei and weapons, goals, story and join chatter off in the mode. Tests: `t_mercs_rules.lua` (pure), `t_mercs_aside.py` (both in a stage:
   no check fixes, no kit writes, roles settle, no "caught up" message).
2. **Start together** - `coop8_mercs_start_line`, `coop8_mercs_field(index)`, `coop8_mercs_params(field)`, `coop8_mercs_way(c)`,
   `coop8_mercs_follow(host, params)`; the start sent from the `requestLoad` hook; the session shows "The Mercenaries". Tests:
   `t_mercs_rules.lua`, `t_mercs_start.py` (host starts, guest arrives in the same stage; character screen shown).
3. **Areas and clock** - `coop8_mercs_leave(c)` -> "go" | "wait" | "game"; `coop8_mercs_all_at_exit(me, friends)`;
   `coop8_mercs_clock_fix(mine, theirs)`. Test: `t_mercs_areas.py` (exit waits for both, clocks within 0.3 s, one goal moves both).
4. **Down and out** - pick-up works in the mode and the clock runs on; all down or time up ends it for all; restart and quit are the
   host's, a guest's quit is their own. Test: `t_mercs_end.py`.
5. **Orbs, doors, money, characters** - a time orb counts for both, ability orbs and money stay each player's own; Chris as a guest is
   seen as Chris. Test: `t_mercs_things.py`.
6. **A whole stage** with two games, then three; full suites; fresh review; notes and status.
