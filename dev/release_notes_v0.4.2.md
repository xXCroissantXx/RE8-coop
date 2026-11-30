# village-coop v0.4.2 (test build)

**New: Co-op in the game's pause menu.** In play, the pause menu has a **Co-op** line under Options: **Go to my
friend**, **Session** (host, find or join a session, invites), **Join a friend**, **Settings** (your friend's body,
co-op messages, supplies) and **Leave co-op**. Mouse, keyboard or controller, in the game's own list; Esc, the pad's B
or a right click goes back a page (the pause menu stays open until you leave the Co-op pages). F9 (or both sticks in)
still opens the co-op menu as before.

**Fixed:**

- **Starting together, as the guest:** when the host started, the guest's game loaded its latest save through a path
  that ignored third person: a third-person player came in **first person on a black screen**. The guest now loads
  through the main menu's own Continue, in their own first or third person, and the screen is drawn.
- If the host starts while the guest has one of the game's screens open over the main menu (Options, Bonuses, the
  difficulty or view choice, the load screen, a question box), the guest's game now waits until that screen is closed
  (at most a minute) instead of starting underneath it, and says so. If the guest starts a game themselves from that
  screen, their own start is kept (the usual join then puts you together).
- Waiting on the game's "press F" screen after loading no longer shows "Couldn't load your save".
- Our cutscene is no longer cut short when the friend moves on to the next chapter.
- A friend's cutscene waiting for your story to catch up now waits while your story is still moving (up to 20 s),
  so the people the scene needs are there.
- Smaller sync fixes: an enemy that first came out during a cutscene no longer ignores the friend's "finished" for
  the rest of the session; the friend's weapon models are rebuilt cleanly after a load; one door request object per
  door instead of a new one each visit; the "hello" after the link restarts is sent again if it was held back; a knife
  slash is only counted as a left one for the right animation names; a "blink error" line in the log at loads is gone.

**Notes:** a test build. Both players should have the same version (v0.4.1 and v0.4.2 can still see each other's
sessions: the network part is unchanged). Tested on two copies of the game on one PC: the pause menu with the real
mouse and keyboard in first and third person (8 checks each: keys, clicks, right click, a double click on Back),
100 rounds of opening and closing its pages, a script reload and a "Reset scripts" stand-in with a page open; the
guest's start in first and third person, with Options open, from the Co-op page, and 25 s on "press F"; the in-game
suite (39 pass, 4 skipped: two need a fight, two the main menu); the main menu checks (11); the installers (80 checks
on stand-in game folders); a 45-minute soak with drops (no crash, memory flat). Not tried: a controller in
the pause menu, the DLC's and The Mercenaries' pause menus (the Co-op line is only added to the story's pause menu).
Send `re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show your Steam name and
SteamID, nothing else).
