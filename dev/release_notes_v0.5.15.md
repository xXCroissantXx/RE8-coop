# village-coop v0.5.15 (test build)

**Two fixes for a guest around a finished game.** Tested with two copies of the game on one PC. **It hasn't been played by two people
over Steam yet.**

**Fixed**
- **A guest couldn't save the finished game.** After the credits the game offers a save, and the mod refused every slot. Now it can be
  saved, and later checkpoints in that host's world don't go over it.
- **A guest who had finished the game couldn't join from the main menu.** If their latest save was a finished game, they got the
  New Game+ difficulty screen instead of the host's world. Now they go straight in. Your own New Game+ works as before.

**Also tested: the later changes between chapters.** From the end of the village part, through Chris's part, to the credits, the guest
stays in the host's world with the right character, and no checkpoint goes into their own saves.

**Not tested:** most of the village's ways from one area to the next (the test copies can't play through the castle by themselves), and
a finished game really saved to the disk.

**Who needs it:** update both. The fixes work in the guest's game.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
