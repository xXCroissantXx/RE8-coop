# village-coop v0.4.1 (test build)

**New: a one-double-click installer, and updates in place.**

- **Windows:** download `village-coop-v0.4.1.zip`, right-click it > Extract All, then double-click **Install.cmd**.
  Nothing to install by hand: REFramework comes in the zip, and if your PC doesn't have Microsoft's .NET 10 runtime
  yet, the installer downloads Microsoft's installer from Microsoft and starts it (Windows asks for permission
  once). No SteamID question.
- **Updating** from any older version: run the new installer the same way. It says "Updating village-coop v0.4 ->
  v0.4.1", replaces the old files, removes the ones this version no longer has, and keeps your settings.
- **Linux / Steam Deck:** download `village-coop-v0.4.1-linux.tar.gz`, extract it, run `bash install-linux.sh`.
  The Steam launch option is still a one-time step by hand (the installer shows it).
- Every file is checked (SHA-256 / SHA-512) before anything in the game folder changes. Started from inside the
  zip, Install.cmd says to extract it first.

**The Co-op menu, fixed and extended:**

- **Fixed:** backing out of the Co-op page (or leaving a session) and clicking Co-op again opened the difficulty
  screen instead, every time, until the game restarted. A click now always acts on the line under the mouse, and Esc
  (or a right click, as on the game's own screens) goes back.
- **Co-op sits right under Continue** in the main menu.
- **Quick join**: joins the first open session found, a friend's first, then a public one.
- **Search sessions** (was Find a session): every open session found, with the host's name, their chapter and first
  or third person; pick one to join it. **More...** shows the next ones.

**Notes:** a test build. Both players need the same version. The installers were tested against stand-in game
folders (`dev/test_installers.py`, 80 checks; the Linux ones with Git Bash on Windows, not yet on a real Linux PC or
Steam Deck); Microsoft's .NET installer itself was not started by the tests. The menu was tested on a copy of the game
with the real mouse and keyboard (opening, backing out and clicking again, the Back line, keyboard only, right click),
a 300-cycle stress test, and the Quick join and Search sessions pages against a pretend search; a session joined
through Quick join between two PCs is not tested yet. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).
