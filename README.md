# village-coop v0.8.5 (test build): play Resident Evil Village together

An online co-op prototype for **Resident Evil Village on Steam**, over Steam (no port forwarding). You and up
to three friends each run your own game; the mod keeps the games one world. The main story, Shadows of Rose and The
Mercenaries can be played together. Two of you can also share one Windows PC, in
[split screen](#split-screen-two-players-on-one-pc-windows). (This page mostly says "your friend": with 3 or 4 of you it goes for each of them.)

What is shared:

- **Your friend's Ethan** in your world: walking, crouching, looking around (the head, like the game's own third
  person), blinking, aiming up and down, gun in hand (with its shots, sounds and muzzle flash, even for a gun you
  don't own), knife slashes and stabs, blocking, opening doors, picking things up, climbing ladders. Each of you
  plays in first or third person, as you like.
- **Your character**: pick who you are (co-op menu > **Your character**): Ethan, Chris (in his coat, his tactical
  gear or with night vision), Rose (Shadows of Rose) or Heisenberg. Your friend sees you as them, and in third person
  you see yourself as them too. Each keeps their own build; Chris and Rose move with their own animations from the
  game (walking, aiming, Chris's knife), Heisenberg with Ethan's. Their own physics (Chris's and Heisenberg's coats and
  hair, Rose's jacket, hood and hair swing) and their own face (blinking). Whoever you are, you hold the guns you really
  have, and your stowed long gun is slung on your back, with its upgrades.
- **The story**: story steps, cutscenes (shown to both; a skip skips for both, or the host makes it a
  vote: **Settings > Game rules > Skip cutscenes**), the on-screen goal. Only cutscenes
  (scenes you can skip) pull your friend in: a scene you play in or look at something in (a book, Rose's crib,
  carrying her) stays yours. In the opening only the host carries Rose; you hear her. The story only ever moves forward: a step your game is already past is left alone. A
  chapter change isn't forced on the other game (that loaded the story without the map): whoever is behind is told
  and plays on to it. The guest checks with the host every 90 s while nothing is going on and takes any story step
  it missed; **Catch up to the host** (F9, or the pause menu's Session page) does it at once.
- **The world**: doors and their locks, closets, drawers, cabinets and story props (one of you opens or shuts one and
  it's open or shut in both games, prompt included), key items placed in puzzles (the crests in the village gate),
  breakable crates and barricades (kicked in by one of you, gone in both), hanging item cages (one shot down comes
  down in both games),
  enemies (who's out, their health, who's dead), and items lying around. Key items go to both of you. Supplies (ammo,
  herbs, scrap, and what enemies and crates drop) are there for each of you: your friend taking theirs leaves yours, also
  in a drawer they opened. **Settings > Game rules > Supplies** switches that to "one shared world", where each is picked up once for
  everyone. Weapons, maps, upgrade parts, Lei and treasures are always each your own.
- **Enemies get tougher the more of you there are** (**Settings > Game rules > Enemy strength**, the host's choice for everyone).
  **Tougher**, unless the host changes it: they take half as many hits again for each friend with you (1.5 times as many for
  two players, 2 for three, 2.5 for four). **Much tougher**: 2, 3 and 4 times as many, and they hit harder. **Normal**: as in
  the game. Alone nothing changes. The game's own hidden difficulty is the host's for everyone.
- **You can't walk through each other** (**Settings > Game rules > Player collision**). It's off in cutscenes, scripted moments, crawl
  spaces and when one of you is down, and it lets go after two seconds if one of you is in the other's way.
- **Heisenberg's battle in the mech**: each of you drives your own, against one Heisenberg with one health bar. When he
  throws one of you out of the mech, the other gets out too and you finish the fight together on foot.
  A beaten mech goes down instead of ending the game: your friend drives up close for three seconds to get it running again.
- **The baby in House Beneviento**: hiding works for both of you. Hide unseen and it goes after your friend; hide while it
  watches and it comes for you. When you both hide, it searches near the one it was after and then gives up. If it catches one of you, the
  other can get them up again. In the lift you can leave together or one after the other: nobody is left behind with it.
- **What your friend blows up**: you see and hear their pipe bombs, mines, flashbangs, grenades and Chris's air strikes. They don't hurt you.
- **Chris's air strikes on the growth's tank count together**, whoever calls them in, and the tank is there for both of you.
- **The barricade shelf in the first lycan siege**: either of you can push it or pull it back, and the other isn't moved.
- **Your Lei, weapons and upgrades stay yours**: each of you has your own Lei and buys your own upgrades. The mod keeps
  a record of your Lei, your weapons and each weapon's upgrades and attachments, and puts it back whenever you load a
  game (Continue or Load Game): joining your friend's chapter, going back to your own save, or an older one. A New
  Game starts a record of its own, and a save only ever gets the record of its own playthrough. (Not after a **Restart**, from the pause menu or the game over screen: that's the game's own
  retry, and your Lei and upgrades go back to the checkpoint, as in the game.) Where the story takes your things away
  for a while and gives them back later, the record waits and nothing changes in your friend's game.
- **Give an item** (pause menu > Co-op > Give an item, or F9): your ammo, healing items and crafting materials, one,
  half or all of a stack, straight into your friend's bag wherever they are. If their bag is full it comes back to
  you. (Village has no item box to share: this is how you hand things over.)
- **Discard to give**: ammo you discard in your inventory (the only thing Village lets you discard) goes to your
  friend: on their ground where you stood when their game can put it there (only items that enemies in that area
  can drop), otherwise straight into their bag. If their bag is full, or their game doesn't answer, it comes back to
  you.
- **The friend marker**: a small chevron over your friend's head with how far away they are, once they're 10 m off
  or more, tinted by their health (amber when hurt, red in danger or down); their name shows while you look their
  way. It stays over them: nothing at the edges of your screen, and it hides on the game's own screens (menus, the
  typewriter, the shop). On the game's **map** your friend is a small dot with their name, pointing the way they face.
  Settings > On screen > **Friend marker**: When far, Always or Off.
- **Going down and getting back up** instead of an instant game over (also after a lycan's kill grab: you're freed
  from the grab when your friend gets you up).
- **The same pace in first and third person**: in the game, walking while aiming is about half as fast in third
  person as in first person; with the mod, whenever you play the main story in third person (as Ethan or as
  Chris), you aim and walk at first person's pace, so you keep up with each other, and you stop as short after a
  sprint. Walking without aiming is already the same speed in both.
- **Your friend's body moves smoothly**: walking and running at their own speed from frame to frame, the gun in
  their hand and the one on their back moving with them; crawling under barbed wire, opening a closet, pushing a
  shelf, dropping down and landing, and every start, stop and turn blend in and out instead of snapping from one
  pose to the next, also when a packet is lost on the way or your game stutters.
- **Lycan grabs on both screens**: when a lycan grabs one of you, the other sees it too: the grabbed player and the
  lycan holding them, in the same place and pose, moving smoothly (so does your friend on a ladder). Lycans that leap
  off a roof or round a wall in one game no longer stay behind in the other, and a lycan that roars no longer ends up
  frozen in a pose, half sunk into the ground, in the other game.
- **Enemies the same on both screens**: the lycans your friend's game runs move smoothly in yours, where they really
  are (no more rubberbanding or sudden jumps), their jaws as in your friend's game, and when one dies, whoever killed
  it, it falls the same way on both screens. In a big fight over Steam they keep moving when a packet is lost on
  the way (they used to freeze until Steam sent it again).
- **Who a lycan goes for**: the nearer of you, switching sooner than before, and a lycan you shoot turns on you for a
  few seconds, so you can pull one off your friend.

**Co-op in the game's main menu:** a **Co-op** line right under Continue opens the co-op page in the game's own menu
(mouse, keyboard or controller; Esc, Backspace, the pad's B or a right click goes back). There you can:

- **Quick join**: joins the first open session found, a friend's first, then a public one.
- **Search sessions**: every open session found, your friends' first, then public ones, each with the host's name,
  their chapter and first or third person. Pick one to join it (**More...** shows the next ones). **Join with a code**
  is for a session hosted with a code: type its four digits, or step through them on a controller.
- **Host a session**: **Public** (anyone with the mod finds it), **Friends only** (your Steam friends find it),
  **With a code** (it isn't listed; whoever you give its four digits to can join) or **Invite only** (nobody finds it; you
  invite friends). You're the session's host.
- **Invites**: sessions your friends invited you to.
- **The lobby**: once you host or join a session, the page becomes the session's lobby. On the left: the session's
  type (or its code), the host's chapter and difficulty, and how many are in it. In the corner: a picture of the chapter
  the host plays or last played, the game's own loading screen. In the castle's main hall: everyone in the session
  standing as their character, with their name, **Host** / **Ready** / **Not ready** and an icon for first or third person over
  their head (click your own icon with the mouse to change it); now and then one of them shivers, looks at their hands or
  shifts their weight. **Your character** is right
  there too.
- As a guest: **Ready** (it reads Ready or Not ready). The host sees it over your head.
- As the host: **Start the game...** > **Continue**, **Load Game** or **New Game** (the game's own lines do the same).
  Your friend's game starts too, in your world (see below), in their own first or third person; a new game starts for
  both at once, on the difficulty and view you pick. Then the usual join puts you together. If someone isn't Ready, the menu says who
  and asks: **Start anyway** starts now for everyone, ready or not, **Back** waits. You can also
  start alone: whoever joins later drops in.
- **Invite a friend**, **Leave session**, **Join a friend** (as before, without a session).

Joining a session from this page (Quick join, Search sessions, Invites) while its host is already playing starts your
game at once, with no Continue to press. You don't need a save: without one you start in the host's world, with a copy of
the host's bag. (Joining from the F9 or pause menu while you play just puts you together.)

**In the host's world:** a guest who joins from the main menu gets a copy of the host's world as it is at that moment
(their chapter, story, doors, items and puzzles) and starts where the host stands. You keep your own weapons, items,
Lei and files (in Chapter 1 and as Chris you get a copy of the host's bag instead). If you die or choose Restart, you
come back in the host's world. If the host leaves, you can play on. Loading one of your own saves takes you back to
your own game.

**Keeping your co-op progress:** the first time, save at a **typewriter** in the host's world and pick an **empty slot**.
That slot is your **co-op save** with this host, and checkpoints save there too from then on. Until you've done that,
nothing from the host's world is saved. Your own saves can't be picked there: the mod refuses any used slot that isn't
your co-op save with this host.
- **Joining the same host again:** you get their world as it is then, with the items from your co-op save.
- **Playing on alone:** main menu > **Co-op** > **Continue co-op game**, or load that slot like any other save.
- **Lei, weapons and upgrades** from co-op stay in the co-op save; your own game keeps its own.
- If the host's world is at an earlier point than your co-op save, checkpoints don't save over it. You still can, at a
  typewriter.
- The mod's list of co-op saves is on this PC only. On another PC (Steam Cloud), or with the mod off, that slot loads like
  any other save, and then checkpoints go to your normal autosave.

Already playing, or in another chapter than the host?
**F9** (or the pause menu's Session page) > **Load the host's world** does the same;
it asks first. If the host's game can't send its world (an older version of the mod, a long cutscene), you're told and
start from your own latest save. To always start from your own save: **F9 > Joining**. With no save
at all there is nothing else to start from: you stay at the main menu and can leave the session and join again.

**3 or 4 players:** host a session from the main menu's Co-op page and up to three friends can join it. (Joining a friend
without a session stays for two.) Everyone sees everyone, any of you can get another up, and the host's game has the last word
on the story.

**Shadows of Rose together** (needs the Winters' Expansion, for everyone): the host sets **What to play** to **Shadows of
Rose**. Everyone plays as Rose. A new story starts for all of you in the same chapter and difficulty; when the host continues a
save, the guests come into the host's world with a copy of the host's bag. Enemies, key items and doors are shared;
supplies, flasks, weapons and weapon parts are each your own. The masks can be shared out between you, and two of you in the lift ride it
together. The altar takes the masks from whoever carries them. Not checked in co-op yet: her fights played by real people.

**The Mercenaries together** (needs the Winters' Expansion, for everyone): in the lobby the host sets
**What to play** to **The Mercenaries** and picks the stage. The lobby then shows that mode's own characters: everyone picks one
they have unlocked themselves, and stands in the hall as it, armed (Ethan's pistol, Chris's rifle, Heisenberg's hammer). **Start the stage** takes everyone who is ready straight in. The
first time, open The Mercenaries once with the mod so it can see what you've unlocked; until then you pick on the game's own
screens. You share the enemies, the score and
one clock. Money, purchases and abilities are your own. The next area starts when everyone is at the shop's exit; when one
of you finishes an area, all of you move on. A friend can get you up while the clock runs; the run ends when everyone is
down or time is up, and the result shows each player's kills and points under the team's score. Restart and Quit are the host's; a friend who quits leaves alone. The run counts in each player's own
records, as a run alone does. A stage that is already running can't be joined: you wait for the next one.

No SteamID is needed for sessions. A Public session shows your Steam name and chapter to anyone with the mod; Leave
session ends it. While you host (or are in) a session, only the players in it are linked: a friend you entered in
the installer joins through the session too (Invite a friend).

In play, the game's **pause menu** has a **Co-op** line too (under Options): **Go to my friend**, **Give an item**,
**Session** (the same session lines), **Settings** (**Game rules**: enemy strength, skipping cutscenes, player
collision, supplies; **On screen**: your friend's body, the friend marker, enemy health, co-op messages; and your character) and **Join a friend** (**Leave co-op** in its place while you're linked), with
the mouse, keyboard or controller; Esc, the pad's B or a right click goes back a page.
**F9** still opens the same co-op menu as before (on a controller or Steam Deck: press **both sticks in**, L3 + R3).
In F9's menu: D-pad or arrow keys choose, A or Enter selects, B or Backspace goes back.

**Drop in, drop out:** either of you can start, quit and come back at any time. The one who comes in later joins
the other **in the same chapter**: if their save is in another chapter, they're asked to load the host's world
(above), which puts them in yours (the join then goes on by itself). In your chapter their game takes your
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
> friend), and earlier versions in playtests by two real players (the latest on 2026-12-19), whose fixes are in this
> build. Three and four players, Shadows of Rose and The Mercenaries have only been tested with copies of the game on
> one PC. Sessions (v0.4) were tested on one Steam account: hosting each kind, Steam's public list, the pages, both
> games starting together (over the test link). A second player joining a session through Steam needs two accounts and
> is the next thing to try. Not shared yet: bosses' fights checked by eye, the merchant and upgrades (each your own). A
> first-person player doesn't get the third-person-only cutscenes.

## What you both need

- **Resident Evil Village on Steam**, fully updated.
- The **Gold Edition / Winters' Expansion** installed (it adds third-person mode). Your friend's character is built
  from the third-person Ethan's files. You can each play in **first or third person**, whichever you like.
- Nothing else to install by hand: the installer brings REFramework (the mod loader) and, if your PC doesn't have
  it yet, gets Microsoft's **.NET 10 runtime**, which the mod's network part runs on (on Linux / SteamOS it goes
  inside the game's Proton folder).
- No SteamID: sessions and F9 > Join a friend find each other through Steam. (To set a fixed friend anyway, run the
  installer from a terminal with `-FriendId <SteamID64>` on Windows or `--friend-id <SteamID64>` on Linux.)

## Install or update on Windows

1. Close the game.
2. Download **village-coop-v0.8.5.zip** from the release page, right-click it > **Extract All...** > Extract.
   (Install.cmd doesn't work from inside the zip: it says so if you try.)
3. In the window that opens, open the **village-coop-v0.8.5** folder and double-click **Install.cmd**. It:
   - finds Resident Evil Village in your Steam libraries;
   - installs **REFramework** (the tested nightly-01480 build, in the zip's `bundled` folder; each file's SHA-256 is
     checked before use);
   - copies the mod into the game's `reframework` folder, removes files an older version had, and keeps your
     settings;
   - if **Microsoft .NET 10** isn't on your PC yet, downloads Microsoft's .NET 10 installer from Microsoft (about
     31 MB, SHA-512 checked) and starts it: Windows asks for permission, click **Yes**.

   It asks nothing else, except when another mod already put a different `dinput8.dll` in the game folder: then it
   asks before replacing it and keeps the old one as `dinput8.dll.backup`. If Windows says "Windows protected your
   PC", click **More info** > **Run anyway** (the installer is a plain script, `install-village-coop.ps1`, and isn't
   signed).
4. Start the game from Steam. **The first start takes a few minutes longer** while REFramework sets itself up.

**Updating:** download the new version's zip and do the same (Extract All, then Install.cmd). It shows
"Updating village-coop v0.8.4 -> v0.8.5", replaces the old files and keeps your settings. You both need the same
version.

## Install or update on Linux / SteamOS (Steam Deck)

1. Close the game. On a Steam Deck, switch to **Desktop Mode** (Steam button > Power > Switch to Desktop).
2. Start the game once from Steam and quit at the title screen if you never played it on this machine (this makes
   the game's Proton folder).
3. Download **village-coop-v0.8.5-linux.tar.gz** from the release page, extract it anywhere (on the Deck:
   right-click > Extract > Extract archive here), open a terminal in the extracted folder (Konsole: right-click in
   the folder > Open Terminal Here) and run:

   ```
   bash install-linux.sh
   ```

   It does the same as the Windows installer (finds the game in every Steam library, SD card included; installs the
   bundled REFramework; copies the mod, removes files an older version had and keeps your settings; asks nothing unless another mod's
   `dinput8.dll` is in the game folder).
   It also puts the Windows **.NET 10 runtime** into the game's own Proton folder
   (`steamapps/compatdata/1196590/pfx`), downloaded from Microsoft the first time (about 37 MB, SHA-512 checked).
   Nothing is installed on your Linux system and no `sudo` is needed. It needs `python3` (and `curl` for that
   download), which SteamOS and almost every Linux already have.
4. **In Steam, the first time only:** right-click Resident Evil Village > **Properties** > General > **Launch
   Options**, and paste:

   ```
   WINEDLLOVERRIDES="dinput8=n,b" %command%
   ```

   Without this, Proton ignores REFramework and the game starts without the mod.
5. Start the game from Steam (Game Mode on the Deck is fine). The first start takes a few minutes longer.

**Updating:** extract the new version's archive and run `bash install-linux.sh` in it; the launch option stays.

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

## Split screen: two players on one PC (Windows)

The player beside you can join your co-op lobby. The screen is split while you play, and one picture for both of you in the
lobby, while loading and in cutscenes you're both in. You need a controller for at least one of you,
and room for two games: about **24 GB of free memory** (memory and page file together) and a strong graphics card.

1. In the main menu pick **Co-op > Host a session > Split screen**, or **Add a player on this PC** in a lobby you host.
2. Pick what each of you uses (one keyboard and mouse at most), top and bottom, side by side or one monitor each, and
   press **Add player 2**. A second game starts behind yours: about 40 seconds, some minutes the first time.
3. When it says *Player 2: press any button on your controller*, do that: the controller is theirs from then on.
4. Player 2 is in the lobby with you and Ready by themselves. **Player 2's character** shows them their own lobby, to pick one,
   until they pick Ready (player 1 gets the screen back with Esc or B). From there it's the same co-op as online, with you as the host.

Each of you has your own pause menu, bag and map, in your own half. Scenes you do something in stay split. In a cutscene on
one picture, player 1 skips for both. With one monitor each, each game simply stays on its own monitor.

**Remove player 2** (in the lobby, or in play under Pause > Co-op > Session) closes their game and gives you the whole screen
back, with your own settings. If their game closes by itself, the same place has **Bring player 2 back**.

- **You play on your normal saves**, as you do online. **Player 2 has their own**, and gets a co-op save at their first
  typewriter, as an online guest does.
- If two games are too much for the PC, set **Graphics** to *Lighter for both* and lower the frame rate on the same page.
- It makes **a copy of the game's folder** beside the real one, named *... - split screen player 2*. It shares the big files
  with the game, so it takes only about 250 MB. The game must be on an NTFS drive.
- **Before you uninstall or move the game** in Steam, run Uninstall.cmd: the copy shares the game's files, so while it is
  there the space isn't freed. (Too late? Delete that folder by hand.)
- Not in this version: friends online in the same session, three or four players on one PC, adding a player in the middle of
  play, Linux and Steam Deck.

## If something's wrong

Send each other these two files from the game folder. They hold no passwords, but they do show both players' Steam
names and SteamIDs, and the game folder's full path (which can include your Windows user name):

- `reframework\data\coopnet_status.txt`: the connection (`state`, `recv`, `relayStatus`).
- `re2_framework_log.txt`: REFramework's log, with `[CoopNet]` and `[coop8_...]` lines.

(On Linux / SteamOS the game folder is `steamapps/common/Resident Evil Village BIOHAZARD VILLAGE` in your Steam
library; in Steam: right-click the game > Manage > Browse local files.)

Things to check:

- **Nothing appears:** check that `recv` in `coopnet_status.txt` goes up. If it stays at 0, check that you both
  have the same village-coop version (F9 shows it) and join again. If you set a friend's SteamID64 with
  `-FriendId` / `--friend-id`, check that each of you set the *other's*.
- **"couldn't load _GE/..."** in the log: the Winters' Expansion files are missing (the Gold Edition or the DLC
  isn't installed), so your friend's character can't be built.
- **Something differs between your games** (a door open in one, a crate whole in the other): the log's
  `[coop8_check]` lines say what: `differs ...` (found), `fixed ...`, `left ...` (reported, not fixed) and a
  `summary` each minute. F9 > **World check**: Report only stops its fixes; Off turns it off.
- **Tab doesn't open the inventory while you run:** Shift (run) + Tab is Steam's overlay shortcut, and while the
  overlay is up the game gets no Tab. Let go of Shift before Tab, or change Steam's shortcut (Steam > Settings > In
  Game > Overlay shortcut keys) or the game's run key.
- **A console window:** REFramework's C# add-on has one; the installer sets it to stay hidden. It isn't needed to
  play. To see it, press Insert > **REFramework.NET** > **Show Console Window**; don't close it while the game runs
  (that closes the game too), untick the box instead.

## Turn it off

Windows: double-click **Uninstall.cmd**. Linux / SteamOS: `bash uninstall-linux.sh`. It removes REFramework's
`dinput8.dll` (only if it's the one this installer put there), the mod's files, and split screen's two copies of the game
(except their notes about the split-screen saves, a few small files). Your saves and settings are never
touched, and Microsoft .NET stays installed (other programs may use it).

## Credits

- Built on **Molded Together** (RE7 online co-op, MIT) by xXCroissantXx & Kingkiller1195: the network plugin
  (`CoopNet.cs`, ported to Village's older Steam networking) and the ghost's design (animation recipe,
  interpolation and clip choice).
- Split screen follows **re7mp** by kingkiller1195 (MIT): the copies, the windows, the saves in Steam, and the in-game steps.
- The badges file for the **Molded Together launcher** (`coop8_badges.lua`) is by kingkiller1195 (MIT). The mod notes what you finished
  together (chapters, story, Mercenaries stages) in `reframework/data/coop8_badges.json`, on your PC only, without names or Steam IDs.
  Friends' games are told that you finished it.
- The spawn recipe for a drawable character follows **EMV Engine** by alphazolam (MIT).
- **REFramework** by praydog (MIT): its tested build travels unchanged in the packages' `bundled` folder; see
  THIRD-PARTY.txt. Microsoft's .NET runtime is Microsoft's, downloaded from Microsoft when needed.
- Made with **coop-anything** (github.com/cranebeaker/coop-anything); research notes are in
  `games/resident-evil-village` there.
- The code, tests and these notes were written with **Claude Code** (Anthropic's Claude Opus 5.5 and 5.6), directed and
  playtested by the owner; every change was checked on two copies of the game before release.
