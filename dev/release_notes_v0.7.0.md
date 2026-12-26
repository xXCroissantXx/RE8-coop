# village-coop v0.7.0 (test build)

**Enemies now get tougher the more of you there are.** There is also a results screen for The Mercenaries, a vote to skip cutscenes,
sessions you join with a code, and a picture of the chapter in the lobby. It has all been tried with copies of the game on one PC.
**It hasn't been played by real people over Steam yet.**

**New**
- **Enemy strength** (Settings > Game rules, the host's choice for everyone). It starts on **Tougher**, so co-op fights are harder than in
  v0.6.5. Pick **Normal** to have them as they were. Playing alone, nothing changes.

  | Players in the same chapter | Tougher | Much tougher |
  |---|---|---|
  | 2 | 1.5 times the hits | 2 times the hits |
  | 3 | 2 times the hits | 3 times the hits |
  | 4 | 2.5 times the hits | 4 times the hits |

  On Much tougher, enemies also hit you 25% harder. The game's own hidden difficulty, which goes up and down with how well you play,
  is now the host's for everyone.
- **The Mercenaries' results** show each player's kills and points under the team's score.
- **Vote to skip cutscenes** (Settings > Game rules > Skip cutscenes). The host can turn it on. Otherwise a skip still skips for everyone.
- **Host with a code**: the session isn't listed, and whoever you give its four digits to can join (Search sessions > Join with a code).
- **A picture of the host's chapter** in the lobby.
- The pause menu's co-op settings are in two pages now, **Game rules** and **On screen**.

**Fixed**
- In the pause menu's co-op pages, the mouse could choose another line than the one you pointed at, and the list could slip up a line
  after you scrolled past its end.
- The pause menu's co-op settings had more lines than fit, so the last ones (Your character, Back) weren't shown.

**Not checked yet**
- Joining with a code from another Steam account, and Steam connections between more than two players.
- A vote with three or four players, and tougher enemies in a fight with three or four.
- A controller on the pause menu's new pages.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.
- The Mercenaries played as Heisenberg or Lady Dimitrescu; her claws may go through her dress on a friend's screen in a stage.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.
- With three or four players, one hit may rarely count twice.
- With four copies of the game open on one PC, a game often crashed while a Mercenaries area loaded. It never happened with three, and
  each of you has your own PC, so it isn't expected in a real session.

**Who needs it:** everyone in a session should update, so that you all have the same version. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
