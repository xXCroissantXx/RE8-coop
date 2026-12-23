# village-coop v0.6.2 (test build)

**Fixes the mask altar in Shadows of Rose, and things your friend opened that were lost when you saved.** Tested with two, three and
four copies of the game on one PC.
**It hasn't been played by real people over Steam yet.**

**Fixed: Shadows of Rose**
- The mask altar in the castle: when you shared the three masks out between you, the altar could never be finished and her story stopped
  there. Now it takes the masks from whoever carries them, in everyone's game. Placing one no longer moves your friend's camera or opens
  their bag.

**Fixed: saves (main story too)**
- Levers, some gates and some key doors that your friend had used looked right in your game, but were saved as if nobody had touched them.
  After loading that save they could be shut again. They are now saved as you see them.
- This doesn't repair saves you've already made. If a door or gate is shut again in one, playing on with the friend whose game still has it
  open should bring it back.

**Fixed: doors**
- When your friend unlocked a key door before your story had reached it, your game forgot. Now it opens once your story gets there.

**Checked for the first time**
- Four players together: starting the story from the lobby, seeing each other, a fight, one leaving, and a whole stage of The Mercenaries.

**Not checked yet**
- Steam connections between more than two players.
- Saving and loading a real save with these fixes. The tests check what the game would write to the save, because the test copies aren't
  allowed to save.
- Shadows of Rose: her last escape walk, and her fights played by real people. The tests moved her story on by script.
- The Mercenaries: the tests finish areas by script instead of fighting. Nobody has played as Heisenberg or Lady Dimitrescu yet; her claws
  may go through her dress on a friend's screen in a stage.

**Known problems**
- With four copies of the game open on one PC, a game sometimes crashed while a Mercenaries area loaded. It never happened with three,
  and each of you has your own PC, so it isn't expected in a real session, but the exact cause isn't known.
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.

**Who needs it:** everyone. v0.6.0 to v0.6.2 can still see each other's sessions, but with a friend on an older version the mask altar
still can't be finished when you share the masks out. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5 and 5.6), directed by the owner.
