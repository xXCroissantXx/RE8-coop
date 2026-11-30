# village-coop v0.4.3 (test build)

**New: hanging item cages are shared.** The cages hanging around the village (shoot one down for the scrap, lei or
ammo inside) now come down in both games: when one of you shoots a cage down, the same cage falls and breaks in your
friend's game too and drops its item there. The item follows the **Supplies** setting, like other supplies (by
default it's picked up once for both). A cage your friend shot down somewhere you aren't comes down when you get near
it, and a friend who joins or reloads gets every cage that's already down.

**Fixed:**

- **After a load, your friend's head stopped following where they look, and the log filled with errors (v0.4.2).**
  When either of you loaded a save or retried after dying, the game built your friend's body again, but the head
  look kept working on the old one: about 120 "set_LocalRotation" error lines a second in `re2_framework_log.txt`,
  and a still head, until the other player reloaded too. The head look and the spine's aim bend now follow the
  rebuilt body.

**Notes:** a test build. Both players should have v0.4.3 (v0.4.2 and v0.4.3 still find each other's sessions; a
v0.4.2 game just doesn't share the cages). Tested on two copies of the game on one PC: a cage break sent once,
received without being sent back, waiting until the cage is near, sent again to a friend who reloads, and a break
crossing the link in about a second; after a load the head look works with no error line (1,221 lines in 10 s
before the fix); the in-game suite (42 pass, 5 skipped: two need a fight, two the main menu, one runs on the other copy; 0 fail); the installers (80 checks on stand-in game folders). Not tried:
shooting a cage with a real gun (the test copies can't aim upward), a later chapter's village. Send
`re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show your Steam name and
SteamID, nothing else).
