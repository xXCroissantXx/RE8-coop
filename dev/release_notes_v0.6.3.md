# village-coop v0.6.3 (test build)

**Runs lighter: about half the mod's own work in a fight, and most of its short hitches are gone.** Nothing new to play. Tested with
two, three and four copies of the game on one PC.
**It hasn't been played by real people over Steam yet.**

**Faster**
- In a fight with 7 lycans the mod now takes about 2.3 ms of each frame (it was 4.6), and in the quiet village about 1.5 ms (it was
  2.3). Measured on one PC; yours will differ. At 60 fps a whole frame is 16.7 ms.
- Every message to your friend used to stop your game for about 5 ms, and in a fight several came at once. Now they cost next to nothing.
- When somebody joins, matching the two worlds is spread over several frames instead of done in one. One repair can still take 8-11 ms.

**Not checked yet**
- Steam connections between more than two players.
- Saving and loading a real save with the save fixes of v0.6.2. The tests check what the game would write to the save, because the test
  copies aren't allowed to save.
- Shadows of Rose: her last escape walk, and her fights played by real people. The tests moved her story on by script.
- The Mercenaries: the tests finish areas by script instead of fighting. Nobody has played as Heisenberg or Lady Dimitrescu yet; her claws
  may go through her dress on a friend's screen in a stage.

**Known problems**
- With four copies of the game open on one PC, a game often crashed while a Mercenaries area loaded: the graphics card gives up. It never
  happened with three, and each of you has your own PC, so it isn't expected in a real session, but the exact cause isn't known.
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.

**Who needs it:** anyone who wants the smoother game; it helps the PC it is installed on. You can play with friends on v0.6.2. On v0.6.0 or
v0.6.1 the mask altar in Shadows of Rose can't be finished when you share the masks out, so they should update. The mod tells you when
your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5 and 5.6), directed by the owner.
