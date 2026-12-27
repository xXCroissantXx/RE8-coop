# village-coop v0.8.0 (test build)

**Two people can now play on one PC, in split screen**, each with half the picture and their own controller. This version also fixes two ways
of starting a co-op game that went wrong. It has all been tried with copies of the game on one PC. **It hasn't been played by real people
yet, and split screen hasn't been tried with real controllers.**

**New: split screen (Windows)**
- After installing, start Steam and double-click **Split screen.cmd** in the same folder as Install.cmd. Pick what each player uses (one
  keyboard and mouse at most) and how to split the picture (top and bottom, or side by side), then press **Start**.
- Both players land in the co-op lobby together. From there it's the same co-op as online: the main story, Shadows of Rose (with the DLC)
  and The Mercenaries.
- **It has its own saves.** Player 1's begin as a copy of your normal saves, which are never changed. Player 2 gets a co-op save of their own
  at the first typewriter.
- Music and voices come from player 1's game, and effects from both.
- If one game closes, the other goes on, and the window offers to start it again.
- You need room for two games: about 24 GB of free memory (memory and page file together) and a strong graphics card. **Lighter graphics** in the
  window helps. It makes two copies of the game's folder that share the big files, about 250 MB each.

**Fixed**
- **Shadows of Rose** started from the co-op lobby put everyone in the main story, in Ethan's house (since v0.6.0).
- **Continue**: a friend whose only saves came from playing as a guest stayed at the menu ("you have no save to continue") when the host continued.

**Not checked yet**
- Split screen with real controllers: two of them, one plus the keyboard, unplugging one, and vibration.
- Split screen on a slower PC. The first start took about 100 seconds here and can take much longer elsewhere.
- Joining with a code from another Steam account, and Steam connections between more than two players.
- A vote with three or four players, and tougher enemies in a fight with three or four.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.
- With three or four players, one hit may rarely count twice.
- Close the split-screen games before you run Install.cmd or Uninstall.cmd. With them open, the installer stops with a Windows "in use" error.
- Split screen is for two players on one Windows PC: no online friends in the same session, and no Linux or Steam Deck.
- **Before you uninstall or move the game** in Steam, run Uninstall.cmd. Split screen's two copies share the game's files, so the space isn't
  freed while they are there.

**Who needs it:** everyone in a session should update, so that you all have the same version. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Split screen follows [re7mp](https://github.com/kingkiller1195/re7mp) by kingkiller1195 (MIT).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
