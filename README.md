# village-coop v0.4 (test build): play Resident Evil Village together

An online co-op prototype for **Resident Evil Village on Steam**, over Steam (no port forwarding). You and one
friend each run your own game; the mod keeps the two games one world.

What is shared:

- **Your friend's Ethan** in your world: walking, crouching, looking around (the head, like the game's own third
  person), blinking, aiming up and down, gun in hand (with its shots, sounds and muzzle flash, even for a gun you
  don't own), knife slashes and stabs, blocking, opening doors, picking things up, climbing ladders. Each of you
  plays in first or third person, as you like.
- **The story**: story steps, cutscenes (shown to both; a skip skips for both), the on-screen goal. A chapter
  change isn't forced on the other game (that loaded the story without the map): whoever is behind is told and plays
  on to it.
- **The world**: doors and their locks, drawers, cabinets and story props, key items placed in puzzles (the crests
  in the village gate), breakable crates and barricades, enemies (who's out,
  their health, who's dead), and items lying around. Key items go to both of you. Supplies (ammo, herbs, scrap) are picked up
  once for both by default; the co-op menu switches that to "each your own".
- **Going down and getting back up** instead of an instant game over.

**Co-op in the game's main menu:** a **Co-op** line right under Continue opens the co-op page in the game's own menu
(mouse, keyboard or controller; Esc, Backspace, the pad's B or a right click goes back). There you can:

- **Quick join**: joins the first open session found, a friend's first, then a public one.
- **Search sessions**: every open session found, your friends' first, then public ones, each with the host's name,
  their chapter and first or third person. Pick one to join it (**More...** shows the next ones).
- **Host a session**: **Public** (anyone with the mod finds it), **Friends only** (your Steam friends find it) or
  **Invite only** (nobody finds it; you invite friends). You're the session's host.
- **Invites**: sessions your friends invited you to.
- As the host: **Start: Continue**, **Start: Load Game** or **Start: New Game**. Your friend's game starts too, from
  their own latest save (a new game asks them first if they have a save), each in their own first or third person.
  Then the usual join puts you together. You can also start alone: whoever joins later drops in.
- **Invite a friend**, **Leave session**, **Join a friend** (as before, without a session).

No SteamID is needed for sessions. A Public session shows your Steam name and chapter to anyone with the mod; Leave
session ends it. While you host (or are in) a session, only the two of you in it are linked: a friend you entered in
the installer joins through the session too (Invite a friend).

In play, press **F9** for the co-op menu (on a controller or Steam Deck: press **both sticks in**, L3 + R3): go to your
friend, show or hide their body, co-op messages, supplies, and **Session** (the same session lines). In the menu:
D-pad or arrow keys choose, A or Enter selects, B or Backspace goes back.

**Drop in, drop out:** either of you can start, quit and come back at any time. The one who comes in later joins
the other **in the same chapter**: if their save is in an earlier chapter they're asked to play on to yours, if it's
in a later one to load a save from yours (the join then goes on by itself). In your chapter their game takes your
story, doors, enemies and key items, and puts them next to you. Nothing from the joiner's save moves your game. If
either of you loads a save later, the other's world is sent again, so you both stay in the same world.

**Host and guest:** in a session, its host is the **host** and the one who joined is the **guest**. Without one,
whoever was playing first is the host; the one who joins is the guest (if you both start together, the game picks
one). The guest follows the host's objectives: the goal on the guest's screen is always
the host's. Story steps, doors, enemies and items are still shared both ways, so either of you can open the way.
If the host leaves, the guest carries on alone, and whoever comes next joins them. F9 shows who leads. To join without typing a SteamID: **F9 > Join a friend** lists
your Steam friends who are playing with the mod. **F9 > Leave co-op** stops sharing; your game keeps going.

Works on **Windows** and on **Linux / SteamOS (Steam Deck)** through Proton. A Windows player and a Linux player
can play together: the connection goes through Steam either way.

> **This is a test build.** Everything above has been tested with two copies of the game on one PC (a bot as the
> friend), and in one playtest by two real players (2026-11-29, one in first person, one in third), whose fixes are
> in this build. Sessions (v0.4) were tested on one Steam account: hosting each kind, Steam's public list, the pages,
> both games starting together (over the test link). A second player joining a session through Steam needs two
> accounts and is the next thing to try. Not shared yet: bosses' fights checked by eye, the merchant and upgrades (each your own), saving
> (each game saves its own), hanging item cages. A first-person player doesn't get the third-person-only cutscenes.

## What you both need

- **Resident Evil Village on Steam**, fully updated.
- The **Gold Edition / Winters' Expansion** installed (it adds third-person mode). Your friend's character is built
  from the third-person Ethan's files. You can each play in **first or third person**, whichever you like.
- **Windows only:** the **.NET 10 runtime** ("`.NET Runtime 10`", Windows x64) from
  https://dotnet.microsoft.com/download/dotnet/10.0. The installer tells you if it's missing. (On Linux / SteamOS
  the installer puts it inside the game's Proton folder for you.)
- Only for "Join a friend" without a session: each other's **SteamID64** (the 17-digit number starting with
  `7656119`, in your Steam profile's web address). Sessions need none: the installer lets you skip it.

## Install on Windows

1. Close the game.
2. Download **village-coop-v0.4.zip** from the release page and unzip it anywhere.
3. Double-click **Install.cmd**. It:
   - finds Resident Evil Village in your Steam libraries;
   - downloads **REFramework** (the tested nightly-01433 build) from its official GitHub release and checks each
     file's SHA-256 before using it;
   - copies the mod into the game's `reframework` folder;
   - asks for your **friend's SteamID64** (Enter skips it: sessions don't need it).
   If another mod already put a different `dinput8.dll` in the game folder, it asks before replacing it and keeps
   the old one as `dinput8.dll.backup`.
4. Start the game from Steam. **The first start takes a few minutes longer** while REFramework sets itself up.

## Install on Linux / SteamOS (Steam Deck)

1. Close the game. On a Steam Deck, switch to **Desktop Mode** (Steam button > Power > Switch to Desktop).
2. Start the game once from Steam and quit at the title screen if you never played it on this machine (this makes
   the game's Proton folder).
3. Download **village-coop-v0.4-linux.tar.gz** from the release page (the .zip has the same files), extract it
   anywhere (on the Deck: right-click > Extract > Extract archive here), open a terminal in the extracted folder
   (Konsole: right-click in the folder > Open Terminal Here) and run:

   ```
   bash install-linux.sh
   ```

   It does the same as the Windows installer (finds the game in every Steam library, SD card included; downloads
   REFramework and checks it; copies the mod; asks for your friend's SteamID64). It also downloads the Windows
   **.NET 10 runtime** from Microsoft (about 35 MB, SHA-512 checked) into the game's own Proton folder
   (`steamapps/compatdata/1196590/pfx`). Nothing is installed on your Linux system and no `sudo` is needed. It needs
   `curl` and `python3`, which SteamOS and almost every Linux already have.
4. **In Steam:** right-click Resident Evil Village > **Properties** > General > **Launch Options**, and paste:

   ```
   WINEDLLOVERRIDES="dinput8=n,b" %command%
   ```

   Without this, Proton ignores REFramework and the game starts without the mod.
5. Start the game from Steam (Game Mode on the Deck is fine). The first start takes a few minutes longer.

To remove it: `bash uninstall-linux.sh`, then clear the launch option.

> **Linux / SteamOS is untested so far.** The installer was tested against a mock Steam library, and the mod's code
> runs as Windows code inside Proton, the same as on Windows. Whether REFramework's C# add-on (which runs the network
> part) starts under Proton has not been checked on a real Linux PC or Steam Deck yet. If `coopnet_status.txt`
> never appears, that is the part that failed: try Proton Experimental (Properties > Compatibility) and send
> `re2_framework_log.txt`.

## Play

1. Both: load into the game, in first or third person (each picks their own). Being in the same area helps (start a
   new game or load saves at the same spot).
2. Walk around. Within a few seconds of both games running, your friend appears where they are in their game.
3. If your friend stops sending (game closed, loading), their character hides after 3 seconds and comes back on
   its own.

## If something's wrong

Send each other these two files from the game folder (they hold no passwords; they do show your Steam name
and SteamID):

- `reframework\data\coopnet_status.txt`: the connection (`state`, `recv`, `relayStatus`).
- `re2_framework_log.txt`: REFramework's log, with `[CoopNet]` and `[coop8_...]` lines.

(On Linux / SteamOS the game folder is `steamapps/common/Resident Evil Village BIOHAZARD VILLAGE` in your Steam
library; in Steam: right-click the game > Manage > Browse local files.)

Things to check:

- **Nothing appears:** check that `recv` in `coopnet_status.txt` goes up. If it stays at 0, check that each of
  you entered the *other's* SteamID64, then run the installer again to fix it.
- **"couldn't load _GE/..."** in the log: the Winters' Expansion files are missing (the Gold Edition or the DLC
  isn't installed), so your friend's character can't be built.

## Turn it off

Windows: double-click **Uninstall.cmd**. Linux / SteamOS: `bash uninstall-linux.sh`. It removes REFramework's `dinput8.dll` (only if it's the one this installer put
there) and the mod's files. Your saves are never touched.

## Credits

- Built on **Molded Together** (RE7 online co-op, MIT) by xXCroissantXx & Kingkiller1195: the network plugin
  (`CoopNet.cs`, ported to Village's older Steam networking) and the ghost's design (animation recipe,
  interpolation and clip choice).
- The spawn recipe for a drawable character follows **EMV Engine** by alphazolam (MIT).
- **REFramework** by praydog (downloaded by the installer from its official release, not included here).
- Made with **coop-anything** (github.com/cranebeaker/coop-anything); research notes are in
  `games/resident-evil-village` there.
