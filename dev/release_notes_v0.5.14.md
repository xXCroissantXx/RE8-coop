# village-coop v0.5.14 (test build)

**Update before you play on from the opening chapter into the village.** This fixes a bug that could overwrite a guest's own autosave.
Tested with two copies of the game on one PC. **It hasn't been played by two people over Steam yet.**

**The bug (v0.5.10 to v0.5.13)**
- It happened to a guest playing in the host's world, when the story went from the opening chapter into the village.
- The guest's mod took that for the guest's own New Game and stopped protecting their saves. The next checkpoint could go into
  **the guest's own autosave**, and after a Restart the guest wasn't in the host's world any more.
- The host's saves weren't touched.

**Now** the guest stays in the host's world when the story goes on, and their own saves stay as they are.

**If it may have happened to you:** the mod copies your saves at every game start, into `reframework\data\save_backups`, and keeps the
last 20. Copy that folder somewhere safe before you start the game many more times.

**Also fixed:** two messages for a guest with no save.

**Not tested:** the later changes between chapters, which the test copies can't play through by themselves.

**Who needs it:** update both. The fix works in the guest's game.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
