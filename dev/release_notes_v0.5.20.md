# village-coop v0.5.20 (test build)

**A co-op lobby in the castle's main hall, a fix for restarts that loaded the wrong save, and a newer REFramework.** Tested
with two copies of the game on one PC.
**It hasn't been played by two people over Steam yet.**

**New: the co-op lobby**
- Host or join a session from the main menu's Co-op page and everyone in it stands in the castle's main hall as their
  character, with their name, Host / Ready / Not ready, and an icon for first or third person.
- Guests pick **Ready**. The host picks **Start the game...** > Continue, Load Game or New Game. If someone isn't ready, the
  menu says who, and **Start anyway** starts for everyone.
- Click your own view icon to change between first and third person (mouse only).
- The main menu and the Co-op page without a session look as before.

**Fixed**
- **Restart after dying, in a New Game you followed your friend into:** it loaded your own old save. It brings you back into
  the host's world now.
- **Co-op saves from such a New Game** were filed under the host's name instead of their Steam ID, so they weren't found the
  next time you joined.
- **Cutscenes over 2 minutes** were skipped for both players. A scene that arrived while your game was still loading could
  leave your story standing still.
- **Enemies:** with two of the same name in one place, the wrong one could die or stay standing in the other game. An enemy
  your friend had finished could stand up again.
- **Doors:** of two doors with the same name in one place, one wasn't shared.
- **The co-op menu's list** could scroll its first line out of reach.
- "Your friend is in a later chapter" no longer comes up when you're in the same cutscene.

**From your playtests**
- **Baby Rose:** only the host carries her and gets the moment on the stairs. The other player hears it and has it marked as
  done.
- **The first village door and the bolt cutter gate:** the slow push, the cutters and the cut chain show in both games.
- **Your friend in first person** moves with the third-person animations on your screen, also in the game's own moves like
  pushing a shelf (ladders and crawls use the same code but weren't tried).
- **Pace:** starting and stopping a walk takes the same time in first and third person.
- **Waiting on the ground after your friend's game is gone** lasts 40 seconds, not 90.
- The mod takes about a quarter less time per frame than v0.5.19.

**REFramework nightly-01480** replaces nightly-01433. The older one could free the game's objects while they were still in
use, and crashed in a stress test the newer one survived. That is the likely cause of the crash in the first lycan siege, not a
proven one. The installer swaps it by itself. If the game still crashes, please send `reframework_crash.dmp` from the game
folder before you start it again.

**Not fixed yet:** the Gyrojet's rocket in the other game (only its muzzle flash shows). After a sprint, a third-person player
stops about 1.3 m further on than a first-person one.

**Who needs it:** update both. If one of you still has v0.5.19, the game says your versions differ, and long cutscenes can
still be skipped for both.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show both players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5 and 5.6), directed by the owner.
