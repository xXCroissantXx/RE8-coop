# village-coop v0.8.0 (test build)

**Two people can now play on one PC, in split screen**, each with their own half and their own controller. This version also fixes two ways
of starting a co-op game that went wrong, and older saves that got another playthrough's Lei and weapons. It has all been tried with copies of the game on one PC. **It hasn't been played by real people
yet, and split screen hasn't been tried with real controllers.**

**New: split screen (Windows)**
- In the main menu pick **Co-op > Host a session > Split screen**, or **Add a player on this PC** in a lobby you host. Pick what each of you uses
  (one keyboard and mouse at most) and how to split the picture, then **Add player 2**.
- A second game starts behind yours, and player 2 lands in your lobby. From there it's the same co-op as online: the main story, Shadows of Rose
  (with the DLC) and The Mercenaries.
- **The screen is split only while you play.** The lobby, loading and cutscenes you're both in fill the whole screen. Each of you has your own pause
  menu, bag and map in your half.
- **Remove player 2**, in the lobby or the pause menu, closes their game and gives you the whole screen and your own settings back. If their game
  closes by itself, **Bring player 2 back** is in the same place.
- **You play on your normal saves**, as you do online. Player 2 has their own.
- Music and voices come from your game, and effects from both.
- You need room for two games: about 24 GB of free memory (memory and page file together) and a strong graphics card. *Lighter for both* on the
  same page helps. It makes a copy of the game's folder that shares the big files, about 250 MB.

**Fixed**
- **Shadows of Rose** started from the co-op lobby put everyone in the main story, in Ethan's house (since v0.6.0).
- **Continue**: a friend whose only saves came from playing as a guest stayed at the menu ("you have no save to continue") when the host continued.
- **Older saves**: after a New Game, loading a save of an older playthrough gave that save the new game's Lei, weapons, upgrades and attachments,
  also when playing alone. Each playthrough now has its own record. (By kingkiller1195.) The first time you load a save made before this version, it
  keeps exactly what is in it. A save that already got the wrong things, and was saved again since, isn't repaired.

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
- Split screen is for two players on one Windows PC: no online friends in the same session, and no Linux or Steam Deck.
- Graphics settings you change in the game's own menu while split screen is on go back to the earlier ones when it ends.
- **Before you uninstall or move the game** in Steam, run Uninstall.cmd. Split screen's copy shares the game's files, so the space isn't
  freed while it is there.

**Who needs it:** everyone in a session should update, so that you all have the same version. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Split screen follows [re7mp](https://github.com/kingkiller1195/re7mp) by kingkiller1195 (MIT).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
