# The guest keeps their co-op progress in a real save slot: design

**Approved by the owner 2026-12-16 ("Approve it").** The owner chose "A real save slot" on 2026-12-16. Builds on
`2026-12-15-host-world-design.md`.

**Why:** in the host's world nothing the guest does is saved. The story they play there, and the weapons, Lei and upgrades
they get, are gone once they go back to their own save. To play the whole game together, the guest needs a save of it.

**It fails if** a guest ever loses one of their own saves.

## Approaches

1. *A real save slot* (picked by the owner): a normal save in the game's own list, which should also load without the mod.
   The danger is writing over the guest's own saves, so most of this design is about preventing that.
2. *A save file of the mod's own*: never near the real saves, but only works with the mod and isn't in the game's list.
3. *The guest's own save moves forward*: rejected; one bad session could ruin it.

## What the guest sees

- **On arrival:** "You're in <host>'s world. Save at a typewriter to keep your progress." Until they do, nothing is saved,
  as today.
- **At a typewriter:** the game's own save list opens. They pick an **empty** slot, and that becomes their **co-op save**.
- **Their own saves can't be picked.** A used slot that isn't a co-op save is refused, and nothing is written: "Slot 3 is your
  own save. Pick an empty slot." With no empty slot left, the mod says so.
- **After that, checkpoints save too:** the game's autosaves in the host's world go to the co-op save, not to the guest's
  own autosave.
- **Joining again:** the guest gets the host's world as it is now, with the items from their co-op save with that host.
- **Playing on alone:** "Continue co-op game (slot 7)" on the Co-op page, or that slot in the game's Load list. Autosaves keep
  going to the co-op save, and Restart brings the co-op world back.
- **Their own game:** loading any other save is the ordinary game again.

## Rules

- **Items stay apart.** Weapons, Lei and upgrades from co-op live in the co-op save; the own save keeps its own. This is an
  exception to the owner's rule of 2026-11-30 (Lei and upgrades follow the player everywhere), as today in the host's world.
- **One co-op save for each host**, or more if the guest picks another empty slot. The newest one is used.
- **Never backwards on its own:** if the host's world is at an earlier point than the co-op save (the host loaded an old save
  or started again), autosaves are held back. Only the guest, at a typewriter, can save over it.
- **When in doubt, don't write.** If the mod's list of co-op saves is missing or doesn't match, every used slot counts as
  the guest's own.

## How

Checked in a test copy on 2026-12-16, with the writing itself blocked:

| Fact | Seen |
|---|---|
| Slots | 0 is the autosave, 1 to 20 are the player's, -1 is the system save |
| Every slot write goes through `SaveLoadManager.SaveViaStart` | it is given the slot number and all the records |
| An autosave can be aimed at another slot | `SaveLoadHelper.StartSaveAuto(nil, 7, false)` reached `SaveViaStart` with slot 7, its title and 808 records |
| Which slots are used, and when each was written | `SaveService.findSaveFileDetailTbl(slot)`: `EmptyData`, `LastUpdateTimeStamp` |
| Skipping `SaveViaStart` writes nothing and the game goes on | both test saves; files unchanged |

- **The list:** `reframework/data/coop8_coopsaves.txt`, one line a slot: the host, the slot's time stamp, the chapter and the
  main story step. A slot counts as a co-op save only while its time stamp matches the list. If the player has since
  saved their own game there, it is theirs.
- **The gate:** `SaveViaStart` in the host's world lets a write through only to an empty slot or one on the list. Everything
  else is skipped as today. This is the last step before the disk, so nothing gets past it.
- **Autosaves:** the slot number is changed from 0 to the co-op save's in a pre-hook on `StartSave` (changed, never skipped:
  it returns an object).
- **Typewriters:** `InteractManualSave` opens again in the host's world. The refusal should come before the game shows
  "saved" (`SlotSaveFlow`, `SelectSlotNumer`); the gate stays as the backstop.
- **Loading a listed slot** puts the mod in a "co-op save" state with the same gate. Restart there uses the copy in memory,
  which the mod already does when the host has gone.
- **Joining** loads the co-op save instead of the newest one before the host's world goes in. To find out: whether the main
  menu's Continue takes its slot from `SaveLoadFlowManager.useContinueSlotNumber`.
- **Lei and weapons:** `coop8_kit.lua` gets a second record for co-op saves, so neither world's Lei is put into the other.
- **Before the first co-op write of a session** the mod copies all the saves, as it does at every game start (newest 20 kept).

## Not in this version

Parties of 3 or 4, the DLC, a guest with no save at all, moving items between the co-op save and the own save, and giving
co-op progress to the own save.

## Testing

1. **Rules, without the game's files:** which slot may be written, stale or missing lists, a host who is behind, no empty slot.
2. **Two test copies, writing blocked:** typewriter, checkpoint, Restart, leaving and joining again, the own save afterwards.
   Each write that would have happened is checked by its slot number and records.
3. **Real writes: needs the owner's yes.** The test copies use the owner's Steam save folder. The plan: copy all the saves
   first, let one test copy write only to slot 20, load it, then delete slot 20 and check that every other file is
   unchanged. Steam Cloud may hold that slot for a short time. A folder outside Steam's was tried and wasn't read.
4. The full suite, with the saves unchanged.

## Done when

A guest can save in the host's world, close the game, load that save alone, and join the host again with the same items; the
tests show no write to any slot that isn't empty or listed; and every own save file is unchanged at the end.
