# village-coop v0.8.5 (test build)

**Hiding from the baby together, and co-op faults found by test players that press the real buttons, on top of [v0.8.4](https://github.com/xXCroissantXx/RE8-coop/releases/tag/v0.8.4).**
**It hasn't been played by real people yet.**

**New**
- **Hiding from the baby in House Beneviento works for both of you.** Hide unseen and it goes after your friend; hide while it watches and it comes
  for you. When you both hide, it searches for a while and gives up. If it catches one of you, the other can get them up again.
- **You see and hear what your friend blows up**: pipe bombs, mines, flashbangs, grenades and Chris's air strikes. They don't hurt you.

**Fixed**
- **Miranda missing in one game**: if a player had a menu, the bag or a pick-up open just as she came out, she never appeared in that player's game. The same could happen with other enemies.
- **Controls dead after a pick-up or a note**: if your friend moved the story on while you were looking at an item or reading, you could be left unable to use anything.
- **Enemies that stopped for good**: when an enemy passed from one player's game to the other's while walking, it could stand still from then on. The baby did it every time.
- **Enemies that jumped back**: when an enemy passed from one player's game to the other's, it could jump back several metres. The baby could then walk right past you for 10 seconds.
- **The last boss of Shadows of Rose** could hang with almost no health left after she passed from one player's game to the other's.
- **Cutscenes in Shadows of Rose when you were far behind your friend**: your scene could start about 8 seconds late, with the room around it missing.
- **House Beneviento's lift**: whoever came second could be shut in with the baby, or stand in a lift that never left. You can now ride up together or one after the other.
- **Chris's tank**: air strikes count together, whoever calls them in. Before, each game counted its own. The tank could also be missing for one of you.
- **The barricade shelf in the first lycan siege**: pushing it dragged the friend along from anywhere, and once pulled back it couldn't be pushed again in the other game. A shelf that enemies broke in one game also stayed whole in the other.
- **The bar of a village gate** stayed across it in the friend's game.
- **Shadows of Rose, House Beneviento**:
  - After a certain story step, one of you could lose control for good when the other was further ahead.
  - The doll puzzles: a doll one of you took out again stayed in place in the other's game. The last puzzle could also stay switched off for one of you.
  - The mannequins that stand still while you look at them now stand still when either of you looks.
  - A mannequin that caught you pulled you down through the floor, where your friend could hardly reach you. You now stay on the floor, and it backs off.
- **The factory's open lift** takes both of you along, up and down, whoever presses the button.

**Checked**
- Test players that press the real buttons played most of the main story from House Beneviento to the final chapter, and most of Shadows of Rose, with two copies of the game on one PC.
- The baby, the barricade shelf, Heisenberg's mech, the three doll puzzles, a mannequin's catch and Miranda's fight, each in both games.
- The bosses again with a menu held open in one of the two games.
- The automatic tests for two, three and four players.

**Not checked yet**
- Any of this with real players over Steam.
- The badges file with real players, after a whole playthrough, and in split screen.
- Split screen with real controllers: two of them, one plus the keyboard, unplugging one, and vibration.
- Split screen on a slower PC. The first start took about 100 seconds here and can take much longer elsewhere.
- Joining with a code from another Steam account, and Steam connections between more than two players.
- The Mercenaries as Heisenberg or Lady Dimitrescu: they aren't unlocked in the save used for testing.
- The daughter in the castle's library: the scripts couldn't bring her out.
- The speed under water, measured in real water.
- The test players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.

**Known problems**
- In one test, a game crashed while it was loading a save. It didn't happen again in six repeats, and the cause isn't known.
- One friend's game crashed in the first lycan siege in earlier versions. It didn't happen in the tests above, but the cause was never proven, so it
  may still happen.
- In one test of v0.8.2 one of the two games stood still in the mech fight. A minimised window may have been the cause, which is fixed now, but that
  isn't proven either.
- Split screen is for two players on one Windows PC: no online friends in the same session, and no Linux or Steam Deck.
- Graphics settings you change in the game's own menu while split screen is on go back to the earlier ones when it ends.
- **Before you uninstall or move the game** in Steam, run Uninstall.cmd. Split screen's copy shares the game's files, so the space isn't
  freed while it is there.

**Who needs it:** everyone in a session should update, so that you all have the same version. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
