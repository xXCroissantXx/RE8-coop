# village-coop v0.8.1 (test build)

**Two fixes on top of [v0.8.0](https://github.com/xXCroissantXx/RE8-coop/releases/tag/v0.8.0)**, the version that added split screen. They were
tested with two to four copies of the game on one PC. **It hasn't been played by real people yet.**

**Fixed**
- **Sprinting in third person** (as Ethan): when you let go of sprint, you were carried 1.1 to 1.75 m further. You now stop within half a metre, as in first
  person, and your friends see you stop in the same place.
- **Three or four players**: one hit could be taken off an enemy's health twice when two friends' messages arrived in a different order. Each hit
  now counts once in every game.

**Not checked yet**
- The new sprint stop with weapons other than the knife and a handgun, and Chris in third person (he keeps the game's own stop).
- A hit that arrives very late on Lady Dimitrescu's last form: covered by a rule test, not by a real fight.
- Split screen with real controllers: two of them, one plus the keyboard, unplugging one, and vibration.
- Split screen on a slower PC. The first start took about 100 seconds here and can take much longer elsewhere.
- Joining with a code from another Steam account, and Steam connections between more than two players.
- A vote with three or four players, and tougher enemies in a fight with three or four.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- Split screen is for two players on one Windows PC: no online friends in the same session, and no Linux or Steam Deck.
- Graphics settings you change in the game's own menu while split screen is on go back to the earlier ones when it ends.
- **Before you uninstall or move the game** in Steam, run Uninstall.cmd. Split screen's copy shares the game's files, so the space isn't
  freed while it is there.

**Who needs it:** everyone in a session should update, so that you all have the same version. With three or four players, the double-hit fix
needs it in every game. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
