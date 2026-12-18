# village-coop v0.5.16 (test build)

**Two fixes: checkpoints in the village's side areas, and a black screen before the main menu.** Tested with two copies of the game on
one PC. **It hasn't been played by two people over Steam yet.**

**Fixed**
- **A guest's checkpoints in House Beneviento, the reservoir and the factory weren't saved.** The village goes back and forth between
  the village itself and those areas, and the mod ordered them by their chapter numbers. A guest whose co-op save was last written in
  the village was told "This world is behind your co-op save: checkpoints aren't saved" in all three. Now the mod reads how far the
  story really went.
- **The screen could stay black on the way to the main menu.** If a guest's automatic start (following the host) came the moment the
  title screen was pressed, the title screen was left half closed, and the next trip to the main menu showed nothing. The start now
  waits until the main menu has been up for a moment and a half.

**Not tested:** the village's doorways from one area to the next (the test copies can't play through the castle by themselves; the
guest's side of a doorway was tested from the start of the village to the castle), and a finished game really saved to the disk.

**Who needs it:** update both. The fixes work in the guest's game.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
