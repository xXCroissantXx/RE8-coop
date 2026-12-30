# village-coop v0.8.4 (test build)

**Badges for the Molded Together launcher, on top of [v0.8.3](https://github.com/xXCroissantXx/RE8-coop/releases/tag/v0.8.3)**, by kingkiller1195.
Nothing else in the game changes. **It hasn't been played by real people yet.**

**New**
- **The mod writes down what you finish together**, for the launcher's badges: the time you spend in each chapter together or alone, the end of the story,
  the end of Shadows of Rose, and Mercenaries stages with their rank.
- It is one small file, `reframework\data\coop8_badges.json`, on your PC. It has no names, Steam IDs or folders in it, and the mod doesn't send it anywhere.
- When you finish something, your friends' games are told, so that each of you counts as the other's witness. Everyone needs v0.8.4 for that.
- Only friends in the same chapter or the same Mercenaries run count. Runs you play on your own aren't written down.
- You see nothing new on the screen.

**Checked**
- The end of the story, the end of Shadows of Rose, a Mercenaries stage won and one lost: both games wrote down the same result, each with one witness.
- The automatic tests for two and three players: the same results as v0.8.3.

**Not checked yet**
- The badges file with real players over Steam, after a whole playthrough, and in split screen. It was tested with two and three copies of the game on
  one PC, with the story's last chapters started by script.
- Split screen with real controllers: two of them, one plus the keyboard, unplugging one, and vibration.
- Split screen on a slower PC. The first start took about 100 seconds here and can take much longer elsewhere.
- Joining with a code from another Steam account, and Steam connections between more than two players.
- The Mercenaries as Heisenberg or Lady Dimitrescu: they aren't unlocked in the save used for testing.
- The daughter in the castle's library: the scripts couldn't bring her out.
- The new speed under water, measured in real water.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.

**Known problems**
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
