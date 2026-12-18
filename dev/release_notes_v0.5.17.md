# village-coop v0.5.17 (test build)

**A full check of the whole mod: around 70 fixes, none of them new features.** Every script, the network part and both
installers were read again, and each problem found was checked before it was changed. Each fix has a test that failed
before it and passes now. Tested with two copies of the game on one PC. **It hasn't been played by two people over Steam yet.**

**What you might notice**
- **Doors:** a door your friend closes no longer shuts on you while you're standing in the doorway.
- **Being down:** your friend's body no longer stands up for a moment while it's down. Being down waits during cutscenes and
  loads. If you die for real while your friend is down, their game is told. A friend in another chapter no longer counts as
  someone who can come and revive you.
- **Items:**
  - Key items are checked before they go in a bag.
  - A guest no longer pushes their own key items into the host's bag.
  - A gift your friend never took comes back to you.
  - "Each your own" items stay each player's, even when the item spot rolled differently in each game.
  - Supply pick-ups follow your own "Supplies" setting.
- **Your friend's guns:** a gun shows in the hand your friend really holds it in (it was always the right hand), and
  muzzle flashes show for guns that were missing them.
- **Carrying the baby:** your friend's baby no longer rebuilds itself every time it blinks.
- **Enemies:** enemies no longer spawn or die in the middle of a load.
- **Saves:**
  - The co-op save list keeps a backup copy.
  - When the game hasn't said which slot it loaded, checkpoints are held back until the next load rather than guessed.
  - "Continue co-op game" waits for the main menu, and works with a finished game.
- **Connection:** the two games now compare mod versions when they connect, and say so if they differ. Messages have
  size limits, and none are sent twice after a quiet spell. A damaged settings file no longer stops the mod.
- **Installers:**
  - Windows: a Steam library whose folder name has accented or non-English letters is found.
  - Linux: an interrupted .NET install is put back in whole.
  - Both: an older backup of `dinput8.dll` is never overwritten, and uninstalling names the backups it kept.

**Not tested:** the village's doorways from one area to the next past the castle, a finished game really saved to the disk,
and the mouse-and-keyboard menu checks. One door test can still fail when run after other door tests: if it is a real
problem, a door you open at the very moment your friend's door news arrives isn't sent to them that once.

**Who needs it:** update both. If one of you still has v0.5.16, the game says your versions differ.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show both players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
