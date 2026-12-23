# village-coop v0.6.1 (test build)

**Fixes for Shadows of Rose and The Mercenaries, and a few for the main story.** Tested with two and three copies of the game on
one PC.
**It hasn't been played by real people over Steam yet, and four players haven't been tried at all.**

**Fixed: Shadows of Rose**
- The lift at the end of the castle: a friend who rode up later was stuck for good. Two of you in the lift now ride it together.
- The three masks: when you shared them out, neither game counted all three.
- Rose's power did nothing to enemies that your friend's game was moving. Mold that spreads now does so in both games.
- The doll in the last room of her part stayed in her first spot in the friend's game.

**Fixed: enemies (main story too)**
- Some enemies never appeared in the friend's game.
- When you left a fight and came back to your friend, enemies could be there that you couldn't see.

**Fixed: The Mercenaries**
- A guest could be left behind when the host quit a stage and started another.
- A time orb hit by two of you at once could give its seconds twice.

**Fixed: elsewhere**
- Going from Shadows of Rose to the main story in one sitting put you in the wrong place, also when playing alone.
- Your friend now sees the Gyrojet's rocket fly.

**Changed**
- In the lobby the characters stand staggered instead of in a straight line.

**Not checked yet**
- Four games at once, and Steam connections between more than two players.
- Shadows of Rose: putting the masks on the altar, her last escape walk, and her fights played by real people. The tests went through
  all her chapters by moving the story on by script.
- The Mercenaries: all 12 stages were run with two games, but the tests finish areas by script instead of fighting. Nobody has played
  as Heisenberg or Lady Dimitrescu yet; her claws may go through her dress on a friend's screen in a stage.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.

**Who needs it:** everyone. v0.6.0 and v0.6.1 can still see each other's sessions, but these fixes need v0.6.1 on both sides; the mod
tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5 and 5.6), directed by the owner.
