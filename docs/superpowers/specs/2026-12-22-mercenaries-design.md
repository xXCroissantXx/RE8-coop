# The Mercenaries in co-op: design

Status: approved by the owner on 2026-12-22 ("Build it") and built the same day in the 4-player copy; see "As built" at the end.
"Measured" is what was found before the build, with two test games on one computer.

## Goal
Friends in a co-op lobby start one Mercenaries stage together and play it as one team: the same enemies, one clock, one score.

## Not in the first version
- Racing each other, or separate scores in one stage.
- Tougher enemies for more players.
- The base game's older Mercenaries without the Winters' Expansion (only the expansion's "Additional Orders" was tried).
- Joining a stage that is already running: a friend waits for the next stage.

## Approaches
| Way | For | Against |
|---|---|---|
| **Share the run (picked)** | The only one that plays as co-op | Most work |
| Race with ghosts | Little work | Nobody fights together |
| Leave it out | No work | The owner wants both modes |

## Measured (two test games, The Village, first area)
- A stage can be started by script, no keys, and is up in about 2 seconds. Both games had the same areas in the same order.
- The friend's body shows in both games.
- Enemies are placed by hand with fixed names (30 in the first area), so the mod's enemy sharing works as it is: enemies that came
  out in one game came out in the other as copies, and one kill counted in both.
- That kill gave both games the same score, combo, enemy count and time bonus. So the team's score needs no adding up.
- The clocks ran about 1.5 seconds apart, because the areas didn't start at the same moment.
- Going down doesn't work yet: the friend's pick-up ran, but the mode had already ended that player's run (clock stopped, still
  lying there).
- Finishing an area in one game doesn't move the other one on.
- Starting by script leaves the mode's title picture over the game. It has to be closed on the way in.
- The mode makes its own save the first time it is opened. The test games' save guard blocked it.

## How it plays
| Part | What happens |
|---|---|
| Start | The host picks "The Mercenaries" in the lobby's start menu, then the stage in the game's own stage screen. Friends are taken along. |
| Who can play | Everyone needs the Winters' Expansion (the game's own check). Somebody without it is told so. |
| Stages | Any stage the host has unlocked, also for friends who haven't. |
| Characters | Each player picks from the characters they have unlocked themselves. Two players may pick the same one. |
| Duke's shop | Each player has their own money and buys their own things. The next area starts when everyone is at the exit. |
| Enemies | Shared, as in the story. |
| Score, combo | One team score: every kill counts for everyone. |
| Clock | One clock, the host's. Time bonuses and time orbs count for everyone. |
| Menus | With a friend in the run the clock goes on while somebody chooses an ability or has the pause menu open. At 0:00 such a menu is closed. |
| Ability orbs | Each player breaks their own copy and picks their own ability. |
| Goal | When one player finishes the area, everyone moves on. |
| Going down | A friend can get you up as in the story, and the clock keeps running. The run ends when everyone is down or time is up. |
| Results | The same result for everyone. "Restart" and "Quit" are the host's; a friend who quits leaves alone. |
| Records | A co-op run counts in each player's own save: high score, rank and unlocks. |

## Rules
- The story is untouched: every new rule asks "are we in The Mercenaries?" first.
- What belongs to the story stays off there: the host's world, co-op saves, the kept Lei and weapons, story steps, the world check.
- The mod writes no save of its own; it leaves the mode's own saving as it is.
- Built in the 4-player copy, for up to 4 players.

## Order of work
1. Start together from the lobby, and back to the lobby afterwards.
2. Areas in step: shop exit, area start, one clock, finishing an area.
3. Going down, time up, results, restart and quit.
4. Orbs, money, doors, and things that differ per character (Chris, Heisenberg, Lady Dimitrescu).
5. A whole stage played by two test games, then three; then the other stages the owner's save opens.

Each step gets its test first. Test games never write a save.

## Open risks
- Ranks are easier with more players, and they count in the save (see Records).
- Heisenberg and Lady Dimitrescu have their own moves; not tried (not unlocked in the save). Friends see them with the
  mod's own bodies (Lady Dimitrescu's was added with the mode's lobby, see 2026-12-22-mode-lobbies-design.md).
- Only The Village was tried. The test copies share the owner's save, which has only The Village, Ethan and Chris open.
- No real two-player session, as with everything in this copy.
