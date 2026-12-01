# village-coop v0.5.4 (test build)

**The same pace in first and third person** (2026-11-30 playtest: "the first person mode seems to walk faster than
the third person mode"). Both modes were timed in a test game with the keys held down. Walking forward, backward and
sideways is the game's same speed in both (2.6 m/s forward, 1.3 backward). Walking while aiming isn't: in the game,
third person aims and walks at half speed (1.3 m/s), first person at nine tenths (2.2 m/s). With the mod, Ethan in
third person aims and walks at first person's pace (2.3 m/s forward, 1.2 backward, 2.3 sideways), so whoever aims in
third person keeps up, and the feet don't slide at that pace. Chris in third person keeps the game's own pace for now
(his wasn't measured).

**A friend who loads a save while down.** Found by the test games: if one of you went down and then loaded a save,
the other game kept them down for good. Their body stayed sitting on the ground, and your own revive stopped working
(with your friend counted as down, nobody was up to get you up, so your fatal hits were real deaths). Now a game that
loads while down tells the other it's up, and a friend's "down" with no news for 100 s is dropped.

**Still open from the playtest:**
- **Lycan grabs don't show on the grabbed player's body in the other game.** A fix was tried and left out of this
  build. It found the grab's animation in the other game in time for every grab, but that copy of the animation
  doesn't play until the game loads it, which happens only while that grab is in use there.
- A closet one of you opens still has to be opened again by the other.
- The friend's inventory that wouldn't open after rejoining: tell us whether the map (M) and the pause menu still
  open, and whether restarting the game fixes it. The knife is no longer handed over since v0.5.3, which was part of
  how it happened.
- Movement looking jittery, Rose's hair, the friend's place in the cellar.

**Notes:** a test build. Both players should have v0.5.4. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
