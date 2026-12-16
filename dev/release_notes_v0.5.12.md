# village-coop v0.5.12 (test build)

**The guest can now keep their co-op progress.** Until now nothing a guest did in the host's world was saved. Tested with two
copies of the game on one PC, with one real co-op save written, loaded after a restart, and loaded without the mod.
**It hasn't been played by two people over Steam yet.**

**How it works for the guest**
- In the host's world, save at a **typewriter** and pick an **empty slot**. That slot is your **co-op save** with this host.
- From then on checkpoints save there too. Until then nothing from the host's world is saved, as before.
- **Joining the same host again** gives you their world as it is then, with the items from your co-op save.
- **Playing on alone:** main menu > **Co-op** > **Continue co-op game**, or load that slot like any other save.

**Your own saves are protected.** In the host's world the mod refuses every used slot that isn't your co-op save with this host,
and your own autosave isn't touched. If the mod can't tell whose slot it is, it doesn't write. It also copies all your
saves when you arrive in the host's world.

**Lei, weapons and upgrades** from co-op stay in the co-op save. Your own game keeps its own.

**If the host is behind:** when the host's world is at an earlier point than your co-op save, checkpoints don't save over it. The
mod tells you, and you can still save at a typewriter.

**On another PC or with the mod off,** the co-op slot loads like any other save, and checkpoints then go to your normal
autosave: the list of co-op saves is kept on this PC.

**Who needs it:** the guest. A host on v0.5.11 works with it, but updating both is simpler.

**Not in this version:** parties of 3 or 4, the DLC, and a guest with no save at all.

**Back up your saves first**, as with every test build. The mod also copies them at every game start, into
`reframework\data\save_backups`, and keeps the last 20. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
