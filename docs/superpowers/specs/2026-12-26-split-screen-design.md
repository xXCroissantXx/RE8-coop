# Split screen: two players on one PC

**Approved by the owner 2026-12-26 ("Approve it"), with the real save test under "Order and testing".** The owner asked for "a local co op split screen mode" on 2026-12-26, with
kingkiller's re7mp as the reference, and picked "Our own launcher" the same day. "My call" marks what the owner hasn't
decided.

**Why:** play Village in co-op with someone in the same room, on one PC and one copy of the game.

**It fails if** it changes the player's own saves, their real game folder, or the settings they use for online co-op.

## Approaches

1. *Our own launcher, one copy of the game per player* (picked by the owner): works by itself, and online co-op already keeps
   two games together. It costs memory, and we maintain the launcher.
2. *Split screen in kingkiller's launcher:* one program for both games, but it depends on their time and releases. The part inside
   the game (below) would be the same, so they can still add it.
3. *Two players inside one game:* less memory, but Village has one player, one camera and one inventory. Most of the mod would
   have to be redone.

## What the players see

They install village-coop as usual, then double-click **Split screen.cmd** in the same folder:

    Village split screen
    ------------------------------------------------------
    Player 1   [ Keyboard and mouse  v ]
    Player 2   [ Controller          v ]
    Screen     [ Top and bottom v ]   on  [ Monitor 1 v ]
    Frame rate [ 60 v ]               [ ] Lighter graphics
    Sound      [ Music and voices from player 1 v ]

    Ready. Your normal saves and game folder stay as they are.
    [ Copy my normal saves again ]
                                       [ Start ]  [ Stop ]

1. **Start** gets both games ready (the first time takes longer, about 250 MB each), opens them and puts each in its place.
2. Each controller player's half says "Player 2: press any button on your controller". That controller is then theirs.
3. Both land in the co-op lobby together, player 1 as the host. It's the lobby online players have: character, first or third
   person, Ready, Start.
4. **Stop** closes both games. If one is closed, the other stays open and the window offers to start the missing one again.

A button in the window puts a shortcut on the desktop. The choices are remembered.

## Rules

- **Split screen has its own saves, for both players.** Player 1's start as a copy of their normal saves, taken at the first
  start, so they carry on from where they are. From then on the two are apart: split-screen progress doesn't show in the normal
  game, and split screen never writes to the normal saves. (My call, the biggest one. See "Why not player 1's real saves".)
- **"Copy my normal saves again"** in the launcher starts split screen over from player 1's newest saves. The split-screen saves it
  replaces are backed up first, and it asks before doing it.
- **Player 2 starts with a copy of player 1's system file** (settings and unlocks) and no story saves, so there are no first-time
  screens. They join player 1's world with today's rules for online guests: a first save at a typewriter makes their co-op save, and
  checkpoints go there too from then on.
- **The keyboard and mouse belong to one player at most.** That game ignores every controller, and a controller player's game
  obeys only their controller, in the game's menus and the mod's own.
- **A controller that disconnects:** that half asks for a button press again. The other player isn't interrupted.
- **Both games are private copies.** The real game folder is only read, so online settings stay as they are.
- **Nothing goes over the internet** between the two games. They talk to each other on this PC only.

### Why not player 1's real saves

It was the first idea. But the mod keeps notes that belong to the saves: which slots are co-op saves, and the Lei, weapons and
upgrades it puts back after a load. Split screen runs in its own copy of the game, so there would be two sets of notes for one
set of saves. Playing split screen, then online, could put old Lei and upgrades back, or let a checkpoint in a co-op save go over
the player's own autosave. Options changed in split screen would reach the normal game too. With separate saves, each set of notes
has its own, copied together at the first start.

## My calls (easy to change)

- **Top and bottom is the default.** The camera keeps its height in both layouts, so a left/right half shows about 46 degrees
  across and a top/bottom half about 119. Side by side and one monitor each can be picked too. Side by side gets a wider
  camera if that looks right in the pictures.
- **Sound:** effects from both games, music and voices from player 1's only, so they don't echo. If Village can't do that
  cleanly, all sound comes from player 1's game. "Everything from both" can be picked.
- **60 frames a second** by default.
- **Memory:** each game took about 12 GB in the test. Start warns when there isn't room for both and suggests Lighter graphics
  (low textures and shadows, faster upscaling).

## How

### Inside the game: one new script, `coop8_split.lua`

It does nothing unless the launcher left a fresh `reframework/data/coop8_split.json` (written at every start and refreshed
while the launcher runs) in a folder that has the copy marker.

| Part | How | Checked on 2026-12-26 |
|---|---|---|
| Picture | MainView `set_DisplayType(0)` | Yes: fills any window, camera shape follows, not stretched |
| Controller | in `app.HIDPadManager.doUpdate`, the merged pad's `Device` = this player's; `get_NullDevice` for the keyboard player | Yes, with stand-in controllers: walking, turning, menus, window in the background |
| The mod's own menus | `coop8_menu.lua` and `coop8_gamemenu.lua` read every pad today: they ask this script instead. The keys that `coop8_lobby.lua` and `coop8_items.lua` read count only for the keyboard player | Not yet |
| Whose controller | controllers are claimed one player at a time; both games see the press, so the other game rules that one out | Not yet; needs real controllers |
| Save folder | `SaveService.set_SaveMountPath("./win64_save_split1")` or `2` as the script loads, checked again before every save | Yes, real writes: both folders save, and load after a restart |
| Window | windowed mode kept, full screen and HDR refused | Not yet; re7mp does this |
| Frame rate, graphics | `via.Application.set_MaxFps`, the test tools' low-texture snippet, `UpscaleType` | Partly |

**If a game can't confirm its save folder, it writes nothing at all** and says so on screen. 
**A copy never touches the normal saves,** also when someone opens it without the launcher: the marker alone picks the split folder
(added with the plan, 2026-12-26).

**Copied saves must be handed to Steam.** The game lists what Steam knows, not what is on the disk: files simply copied into a new
folder counted as 0 saves, and "load slot 3" began a new game. The launcher gives each copied file to Steam once
(`ISteamRemoteStorage.FileWrite`, the same bytes, only names in the two split folders, no game running), as re7mp does.

CoopNet counts and backs up the saves in the fixed `win64_save` folder. Both have to follow the save folder in use, or player 2's
empty folder would count as player 1's full one, and their first save could be refused.

### The link and the lobby: `CoopNet.cs`

A new mode, `"local"`: today's `"udp"` link on 127.0.0.1 plus a stand-in session. The lobby reads everything from the session status
CoopNet writes, so its pages stay as they are once that says player 1 is hosting and player 2 has joined. The plugin needs real work:

- Sessions are tied to Steam mode today, and players are matched by number. The two players get the fixed numbers 1 and 2, used by
  the link and the session alike, so names and markers match (both games run on one Steam account).
- What Steam's lobby carries online (each member's character, view and ready mark) goes over the link instead.
- **Leave, Host, Quick join, Search, invites, codes and Steam status are hidden or off.** The session lasts as long as the
  launcher runs. If one game closes, the other's lobby says it's waiting, and they link again when it's back.

The network version stays 0.90, and nothing changes for online players.

### The launcher: `split-screen.ps1`

PowerShell with a small Windows window, like our installer, so there's no new program file for Windows to warn about. Window
placement uses a little C# compiled as it runs. It needs village-coop installed and Steam running.

- **The copies** go beside the game, as "Resident Evil Village BIOHAZARD VILLAGE - split screen player 1" and "... player 2". The game's
  big files are hard links (no extra space). The settings file and `reframework` are real copies, because the games write
  to them. A marker file says the folder is ours, and the launcher never writes to or deletes a folder without it.
- **Every start** compares the copies with the real game and mod and replaces what changed, so game and mod updates carry
  over. Each copy keeps its own settings.
- **Windows:** no frame, side by side without gaps. A controller player's window can't take the keyboard by a click.
- **It refuses to start, and says why,** when the mod is missing, Steam isn't running, the drive can't make hard links,
  Village is already running, or two players picked the same thing.
- **Uninstall.cmd** also removes both copies, except each one's small `reframework/data` folder (the notes that belong to the
  split-screen saves). Those saves stay too, and it says where both are. A later install picks them up again.

Reused from re7mp (MIT, kingkiller1195), with credit in the README and its license text in the package: the copy rules,
window placement, bringing the keyboard player's game to the front, and the in-game steps above.

## Not in this version

Three or four players, Linux and Steam Deck, online friends joining a split-screen game, and an on-screen divider. The code
shouldn't assume two players where a number would do.

## Order and testing

1. **The save folder first: done 2026-12-26, passed** (`dev/bottest/split_real.py`, `split_steamlist.py`). An empty folder brings up the
   game's first-time settings; with player 1's system file it goes straight to the title. The 7 normal saves were byte for byte the
   same afterwards. Steam Cloud uploads the new folders too and left the normal saves alone.
2. **In the game:** each row of the table on the test copies, with stand-in controllers. Then the full suites, to show online co-op
   is unchanged.
3. **The local lobby:** start, join, Ready, New Game, Continue, quit to the menu and start again, Mercenaries and Rose.
4. **The launcher:** its rules on a made-up game folder, as the installer's tests do, then for real from start to stop, checking
   that the real game folder and saves are unchanged.
5. **Only the owner can test:** real controllers (two controllers, and keyboard plus controller), unplugging one, vibration, and
   how it plays on the sofa.
