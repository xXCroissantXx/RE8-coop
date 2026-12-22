# Shadows of Rose and The Mercenaries in co-op: design

Status: written 2026-12-22 (the owner asked for "both modes"). Shadows of Rose is
built and tested between two test games on one computer, never by two people. The Mercenaries isn't started.

## Rules
- **Only with the expansion.** The game's own check (`app.DLCManager.isActive`) decides. Somebody without it is told so; the mod never
  gets around it.
- **One story at a time.** The game can't change from one story to the other in play. "Load the host's world" from the other story goes
  by way of the main menu, by itself.
- **The two stories' things stay apart.** Saves (slots 0-20 and 41-51), bags, and the kept record of Lei and weapons are never mixed.
- **The main story is untouched.** Every new rule asks "are we in Rose's story?" first.

## Shadows of Rose
| Part | How |
|---|---|
| Start | The host picks "Start: Shadows of Rose" in the lobby. Guests go by the expansion's menu into the same chapter and difficulty. |
| Joining a save | A guest gets the host's world, with the host's bag. Their own bag is kept through a Restart. |
| Saves | Her autosave is never written in the host's world. A typewriter save in an empty slot becomes the co-op save. |
| Friend's look | Rose by default. |
| Enemies | Shared as in the main story. Many carry the same name in one place, so they are numbered. |
| Supplies | Picked up by one, gone for both ("Supplies" setting). |
| Flasks, weapons, weapon parts | Each player's own. |
| Key items | One player finds it, both have it. |
| Doors | Shared. Of two doors in the same place, the running one counts. |

Not looked at yet: her special powers on cores (Mold), the masks' puzzle room, bosses, what enemies drop there, more than the start
of most chapters. Startable chapters: 10_0, 10_1, 10_2_1 to 10_2_5, 10_3, 10_4, 10_5, 10_6.

## The Mercenaries: approaches
A run is short, timed and scored, with its own flow, enemies per wave, shop and saves (`app.MercenariesGameFlowManager`).
1. **Share the run (recommended).** Both start the same stage at once; enemies, time bonuses and the area goals are shared, money and
   the shop stay each player's own, scores are added for the result. Most work; the only one that feels like co-op.
2. **Race.** Both play their own run on the same stage and see each other as ghosts with their scores. Little work, no shared enemies.
3. Leave it out. The mod switches itself off there today.

The owner picked 1 on 2026-12-22. Its design: [2026-12-22-mercenaries-design.md](2026-12-22-mercenaries-design.md).
