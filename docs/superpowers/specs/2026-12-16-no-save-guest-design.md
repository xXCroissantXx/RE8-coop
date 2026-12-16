# A guest with no save joins the host's world: design

**Approved by the owner 2026-12-16 ("Approve it").** Builds on `2026-12-15-host-world-design.md` and `2026-12-16-coop-save-slot-design.md`.

**Why:** a friend who has just installed the game can't join. The mod puts the host's world into the guest's own save as it
loads, so with no save it only offers a new game. They should get in like anybody else.

**It fails if** a guest who does have saves is ever taken for one who has none.

## Approaches

1. *Load the host's world with no save underneath* (approved): the game's own load, asked for without reading a save first.
   Tried on the test copies: it works.
2. *Start a hidden new game, then load the host's world*: two loads, an opening scene to get past, and the new game's first
   checkpoint is an extra save the player never asked for.
3. *Ship a starter save with the mod*: one more file to keep right for every game version, and it would have to be written
   into the player's Steam saves.

## What the guest sees

- **Joining is the same as for everybody:** pick the session, "Getting <host>'s world...", then in at the host's place. No
  question about a new game while the host plays. (A host who starts a new game: as today, both start one.)
- **What they carry:** a copy of the host's things at that moment: weapons, upgrades, ammo, key items, recipes, files and Lei.
  From then on they are their own, as in co-op today. The host loses nothing.
- **What they don't get:** the host's play statistics and challenge progress. Theirs start at zero. The game's button hints
  show as in a new game. The difficulty is the host's.
- **Saving as for other guests:** a typewriter makes their co-op save. Until then nothing is saved, and the arrival message
  says so.
- **Restart** after dying brings the host's world back, also before they have saved.
- **Joining again** with a co-op save is today's way: the host's world, with the things from that save.

## What was measured (two test copies, 2026-12-16, writing blocked)

| Question | Seen |
|---|---|
| Does the game load with no save read? | Yes: `requestLoadGameJump(false)` without `StartLoad`. 0 records of our own, the host's 848 went in, in play as guest |
| Restart with nothing to read (aimed at an empty slot) | **Stuck** on the game over screen behind the game's error box |
| The same direct load instead | Back in the host's world in 11 to 12 s, from that stuck screen and from a clean game over screen |
| Saving there | **Refused:** `coop8_coopsave_stamps()` gives nil with no saves ("not read yet"), and then nothing may be written |
| Is the list of saves read in time? | Yes, before the mod's first frame |
| Records made by us | Ignored by the game, the old ones stay beside them (850 records). Not usable |
| The host's records with their lists emptied | Taken, one of each (848). A new game's has 0 unlocks too |

## How

- **"No saves" needs three yeses:** the game's list has no slot in use and isn't busy; its main menu has no Continue and no Load
  Game; and CoopNet finds no save in the Steam save folder (`data000.bin`,
  `data001Slot.bin` and so on; `data00-1.bin` is the settings and doesn't count). It already knows the folder, for its backups. One
  no or one "don't know": today's way. Asked again at each use; only the menu's answer is kept, from the last time it was
  open, because there is no menu in play. (Clarified in the plan.)
- **Stamps:** `coop8_coopsave_stamps()` gives an empty table, instead of nil, only then. The rules for writing stay as they are:
  only an empty slot or a co-op save of ours.
- **Joining from the menu** (`start_as_guest`, "continue"): ask for the host's world, arm, the view the player chose, then
  `requestLoadGameJump(false)`. If the world can't be had, say why and stay at the menu: there is nothing else to load.
- **Joining in play** (a new game not saved yet): "You need a save of your own first" goes. Nothing is read, they keep their
  own things.
- **The swap:** with no own records, the host's go in; in `GameRecordManager.SaveData` the items, enemies, DLC and unlocks lists
  are emptied and the counts set to 0 (the difficulty stays), in `TutorialManager.SaveData` the list is emptied.
- **Lei and weapons** (`coop8_kit.lua`): an old `coop8_kit.txt` is not put over the host's things.
- **Restart** (game over and pause menu): with no save on disk, the direct load instead of the game's own. The handlers return nothing, so they can be
  skipped.

## Not in this version

Parties of 3 or 4, the DLC, saving on arrival without a typewriter, choosing other starting things.

## Testing

1. **Rules:** every mix of the three answers. Only three yeses count as "no saves".
2. **Two test copies, "no saves" made up, writing blocked:** joining from the menu in both views, host in a scene and no answer,
   things, statistics, Restart before any save from both menus, a typewriter (the slot it would write), joining in play.
3. **Guests with saves:** the existing join and co-op save tests, unchanged.
4. The full suite, with the saves unchanged.

**What can't be tested here:** a Steam account that really has no saves. The test copies share the owner's, so the three
answers are made up there. The first real one will be a friend's game.

## Done when

A guest with no saves joins from the menu, plays, dies, restarts and saves at a typewriter; their statistics are their own; and
a guest with saves notices no change.
