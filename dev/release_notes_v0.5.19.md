# village-coop v0.5.19 (test build)

**A few fixes after v0.5.18: the first lycan house's back window, doors your friend opened, and a likely cause of Tab
not opening the inventory.** Each fix has a test that failed before it and passes now. Tested with two copies of the
game on one PC.
**It hasn't been played by two people over Steam yet.**

**Fixed**
- **The first lycan house's back window:** during the fight there, a lycan rips the boards off the back window, and you
  could climb out through it. The siege then stood still until someone walked round to the front door. Now, while you
  play together, nobody inside that house can climb out of a window until the trigger at the front door has fired.
  Climbing in from outside works as before, and so does every window once that trigger has fired (the game's own
  climbing tutorial uses that window later). Playing alone, nothing changes.
- **Doors your friend opened:** if you shut and reopened such a door very quickly, your opening wasn't sent to your
  friend, so it stayed shut in their game.
- **Tab not opening the inventory:** most likely Steam's overlay. Shift (run) + Tab is its shortcut, and while the
  overlay is up the game gets no Tab. Let go of Shift before pressing Tab, or change Steam's overlay shortcut (Steam >
  Settings > In Game > Overlay shortcut keys) or the game's run key. When Tab does nothing, the log now records whether
  Shift was held.

**Checked, already working since v0.5.18:** the stairs in that house that break under you now break in your friend's
game too, and their story step is done there as well, with no cutscene and nobody moved.

**Not fixed yet:** the Gyrojet's rocket in the other game (only its muzzle flash shows), and the crash in the first lycan
siege (its crash file hasn't arrived). If the game crashes, please send `reframework_crash.dmp` from the game folder.

**Who needs it:** update both. If one of you still has v0.5.18, the game says your versions differ.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show both players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
