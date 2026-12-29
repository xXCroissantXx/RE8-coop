# village-coop v0.8.3 (test build)

**Five co-op fixes on top of [v0.8.2](https://github.com/xXCroissantXx/RE8-coop/releases/tag/v0.8.2)**, found while two and three copies of the
game played on one PC. **It hasn't been played by real people yet.**

**Fixed**
- **Minimising the game** (Alt+Tab out of full screen does it too) stopped your whole world while your friend's went on, and the enemies your game
  runs stood still for them as well. Your game keeps running now while a friend is connected. When you play alone it still pauses.
- **The reservoir's lift could trap you.** If your friend pulled the lever, you could be held at it while the lift left without you, and the game then
  waited forever. Their pull no longer takes hold of you.
- **A friend standing still in a moving lift** was drawn at the bottom of the shaft. You now see them where they are.
- **Shadows of Rose, the doll that hunts you**: she could stand in a different place in each game, or be put away just as she appeared. She is in one
  place for both now.
- **Swimming in third person**: the speed under water could be set wrong when a game loaded.

**Checked since v0.8.2**
- The first lycan siege six times over with 416 kills, and the mech fight against Heisenberg eight times: no crash and no freeze.
- The ways between the village's areas, one player after the other: both doorways, and the lifts of House Beneviento and the reservoir.
- The full test run again, with up to three players, The Mercenaries and Shadows of Rose included.

**Not checked yet**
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
