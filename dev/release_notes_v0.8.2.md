# village-coop v0.8.2 (test build)

**Two fixes on top of [v0.8.1](https://github.com/xXCroissantXx/RE8-coop/releases/tag/v0.8.1)**, found while two to four copies of the game
played through the story on one PC. **It hasn't been played by real people yet.**

**Fixed**
- **Joining a friend who is already playing**: for about the first 12 seconds, your hits on enemies weren't sent to the others, so the enemy's
  health went back up. They count from the moment you're in your friend's world.
- **The short chapter before the last one**: if the host finished it first, their friend was taken out of it and put down in a part of the map
  that wasn't loaded. Each player now plays it to its end and then arrives in the last chapter.

**Checked since v0.8.1**
- The shorter sprint stop in third person with 18 weapons, all within about half a metre. It works for Chris too: the v0.8.1 notes said he keeps the
  game's own stop, and that was wrong.
- The skip vote and tougher enemies with three and four players, and Lady Dimitrescu's last form fought by three.
- The daughter in the castle's armoury: when one player breaks the wall, the cold gets in for both, and both can hurt her.
- The main story and Shadows of Rose from start to end with two copies of the game, no crash. A script moved the story on where a step needs hands, so
  this shows that both games keep up with each other, not how it plays.

**Not checked yet**
- Split screen with real controllers: two of them, one plus the keyboard, unplugging one, and vibration.
- Split screen on a slower PC. The first start took about 100 seconds here and can take much longer elsewhere.
- Joining with a code from another Steam account, and Steam connections between more than two players.
- The Mercenaries as Heisenberg or Lady Dimitrescu: they aren't unlocked in the save used for testing.
- The daughter in the castle's library: the scripts couldn't bring her out.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- In one test of the fight against Heisenberg in the mechs, one of the two games stood still. The cause isn't known, and it didn't happen again in
  ten repeats.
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
