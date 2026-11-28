# village-coop v0.2 (test build): play Resident Evil Village together

An online co-op prototype for **Resident Evil Village on Steam**, over Steam (no port forwarding). You and one
friend each run your own game; the mod keeps the two games one world.

What is shared:

- **Your friend's Ethan** in your world: walking, crouching, aiming up and down, gun in hand (with its shots,
  sounds and muzzle flash, even for a gun you don't own), knife swings, opening doors, picking things up, climbing
  ladders.
- **The story**: story steps, chapter changes (both games go to the same chapter), cutscenes (shown to both;
  a skip skips for both), the on-screen goal.
- **The world**: doors and their locks, drawers, cabinets and story props, breakable crates, enemies (who's out,
  their health, who's dead), and items lying around. Key items go to both of you. Supplies (ammo, herbs, scrap) are picked up
  once for both by default; the co-op menu switches that to "each your own".
- **Going down and getting back up** instead of an instant game over.

Press **F9** in the game for the co-op menu: go to your friend, show or hide their body, co-op messages, supplies.

> **This is a test build.** Everything above has been tested with two copies of the game on one PC (a bot as the
> friend), **not yet by two real players**. Not shared yet: bosses' fights checked by eye, the
> merchant and upgrades (each your own), saving (each game saves its own).

## What you both need

- **Resident Evil Village on Steam**, fully updated.
- **Third-person mode** (it comes with the Gold Edition / Winters' Expansion). Your friend's character is built
  from the third-person Ethan, so the mode must be **on** in both games.
- The **.NET 10 runtime** ("`.NET Runtime 10`", Windows x64) from https://dotnet.microsoft.com/download/dotnet/10.0.
  The installer tells you if it's missing.
- Each other's **SteamID64**: the 17-digit number starting with `7656119`. You can find it in your Steam
  profile's web address, or on the Account details page in Steam.

## Install (both players)

1. Close the game.
2. Unzip this folder anywhere.
3. Double-click **Install.cmd**. It:
   - finds Resident Evil Village in your Steam libraries;
   - downloads **REFramework** (the tested nightly-01433 build) from its official GitHub release and checks each
     file's SHA-256 before using it;
   - copies the mod into the game's `reframework` folder;
   - asks for your **friend's SteamID64**.
   If another mod already put a different `dinput8.dll` in the game folder, it asks before replacing it and keeps
   the old one as `dinput8.dll.backup`.
4. Start the game from Steam. **The first start takes a few minutes longer** while REFramework sets itself up.

## Play

1. Both: switch **third-person mode** on and load into the game. Being in the same area helps (start a new game
   or load saves at the same spot).
2. Walk around. Within a few seconds of both games running, your friend appears where they are in their game.
3. If your friend stops sending (game closed, loading), their character hides after 3 seconds and comes back on
   its own.

## If something's wrong

Send each other these two files from the game folder (they hold no passwords; they do show your Steam name
and SteamID):

- `reframework\data\coopnet_status.txt`: the connection (`state`, `recv`, `relayStatus`).
- `re2_framework_log.txt`: REFramework's log, with `[CoopNet]` and `[coop8_...]` lines.

Things to check:

- **Nothing appears:** check that `recv` in `coopnet_status.txt` goes up. If it stays at 0, check that each of
  you entered the *other's* SteamID64, then run Install.cmd again to fix it.
- **"third-person mode is off"** in the log: switch it on in the game's options.

## Turn it off

Double-click **Uninstall.cmd**. It removes REFramework's `dinput8.dll` (only if it's the one this installer put
there) and the mod's files. Your saves are never touched.

## Credits

- Built on **Molded Together** (RE7 online co-op, MIT) by xXCroissantXx & Kingkiller1195: the network plugin
  (`CoopNet.cs`, ported to Village's older Steam networking) and the ghost's design (animation recipe,
  interpolation and clip choice).
- The spawn recipe for a drawable character follows **EMV Engine** by alphazolam (MIT).
- **REFramework** by praydog (downloaded by the installer from its official release, not included here).
- Made with **coop-anything** (github.com/cranebeaker/coop-anything); research notes are in
  `games/resident-evil-village` there.
