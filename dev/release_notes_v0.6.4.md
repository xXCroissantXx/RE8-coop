# village-coop v0.6.4 (test build)

**Fixes the places where two players could get stuck, in the story, Shadows of Rose and The Mercenaries.** Rose's chapters, all
story chapters but the stronghold, and the main boss fights were gone through with two copies of the game on one PC.
**It hasn't been played by real people over Steam yet.**

**New**
- **Supplies are each your own.** Ammo, herbs, scrap and what enemies drop are there for each of you, also in a drawer your friend
  opened. It is still one shared world. **Settings > Supplies** switches back to one pick-up for everyone.
- **You can't walk through each other.** Off in cutscenes, in handcuffs, in crawl spaces and when one of you is down. **Settings > Player collision**.
- **Heisenberg's battle in the mech:** each of you drives your own, against one Heisenberg with one health bar. A beaten mech goes down
  instead of ending the game, and your friend drives up close for three seconds to get it running again. Both down: game over for both.

**Places that could stop your game, fixed**
- The prologue: a friend standing by Rose's crib never got the dinner scene or the village.
- The handcuff chase and the truck out of the burning barn: the slower player could be left stuck.
- Places that take a key item: used by one player, they could stay blocked for the other (the four flasks, the lift fuse, the mask
  statues, the factory's molding machine and more).
- Lady Dimitrescu's last form couldn't be beaten by two players.
- Heisenberg, the Executioner and Rose's last boss could stop the story. Angie's stabs from both of you now count together.
- "Go to my friend" and joining somebody far away could end in an empty white place.
- The Mercenaries: the start of a run could get lost.

**Also fixed**
- A cutscene that started while your friend was far away played for them without its moving parts (the first house: no curtain, no
  breaking roof). They are now brought to you first, and the scene waits for them.
- Two hits landing on an enemy at the same moment both count.
- Enemies could stand frozen for good after a grab. Bosses no longer change their target every two seconds.
- Your friend's body is hidden in every cutscene.

**Not checked yet**
- Steam connections between more than two players.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.
- The stronghold before Heisenberg's factory (the tests can't start there), the daughter in the concert hall, and a Restart back into
  Heisenberg's battle.
- The Mercenaries played as Heisenberg or Lady Dimitrescu; her claws may go through her dress on a friend's screen in a stage.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- The mod takes slightly more of each frame than v0.6.3 (about 3.2 ms instead of 3.0 in a fight on the PC it was measured on).
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.
- With three or four players, one hit may rarely count twice.
- With four copies of the game open on one PC, a game often crashed while a Mercenaries area loaded. It never happened with three, and
  each of you has your own PC, so it isn't expected in a real session.

**Who needs it:** everyone, and everyone in a session should update: most of these fixes need the new version in both games. The mod tells
you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
