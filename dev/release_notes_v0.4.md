# village-coop v0.4 (test build)

**New: co-op in the game's main menu, and sessions.**

- A **Co-op** line in the game's own main menu (mouse, keyboard or controller) opens the co-op page.
- **Host a session**: Public (anyone with the mod finds it), Friends only (your Steam friends find it) or Invite only
  (nobody finds it; you invite friends). **Find a session** lists your friends' sessions first, then public ones.
  **Invites** shows sessions friends invited you to. No SteamID needed.
- The session's host can **start the game for both**: Start: Continue / Load Game / New Game. The friend's game starts
  too, from their own latest save, in their own first or third person (a new game asks first if they have a save).
- In play, F9 (or both sticks in) has a new **Session** line.

**Fixes from the first playtest's review:**

- A player who joined while in another chapter now keeps track of the host's chapter, keeps their own objectives
  meanwhile, and is never moved to the host in another chapter's map.
- Chapter 1's cutscenes are shared again (they were taken for another chapter's).
- Re-syncs no longer touch enemies the story just removed; the crest-gate crests wait for a settled game and are
  re-sent from anywhere after a reload.
- At the title screen and main menu the mod no longer acts as if you were playing.

**Notes:** a test build. Sessions were tested on one Steam account and over the test link between two copies of the
game; a second player joining through Steam is next to try. Install and remove as before (Install.cmd /
install-linux.sh, Uninstall.cmd / uninstall-linux.sh). Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).
