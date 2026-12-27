# Split screen from the co-op lobby

**Approved by the owner on 2026-12-26.** On 2026-12-26 the owner asked to start split screen in the game instead of with a .cmd, "maybe a new menu
option or if someone wants to play splitscreen while playing online a button to add the second local player in the coop lobby", and picked
"In the lobby" the same day. "My call" marks what the owner hasn't decided.

**Why:** the person next to you joins where everybody else joins, and the two of you can play with friends online.

**It fails if** it harms player 1's saves or settings, makes online play worse for people who don't use it, or leaves a game stuck at half size.

It replaces the launcher window, `Split screen.cmd` and player 1's copy of the game from `2026-12-26-split-screen-design.md` (built and committed as
v0.8.0, never released). What that design says about the picture, controllers, sound and player 2's copy still holds unless this one says otherwise.

## Approaches

1. **Add player 2 to the running game's lobby** (picked by the owner). Player 1 keeps their own game and saves, and it works online. The most work: the
   running game has to shrink, and player 2's traffic has to go through player 1's game.
2. *A menu line that starts what v0.8.0 has.* Little work, but player 1's game closes and two others load, saves are separate, and no online friends.
3. *Two players inside one game.* Village has one player, one camera and one inventory. Not possible without redoing most of the mod.

## What the players see

In the co-op lobby, for the host and for guests:

    Start the game...
    Your character
    What to play
    Invite a friend
    Add a player on this PC
    Leave session

It opens a page:

    Player 1       Keyboard and mouse
    Player 2       Controller
    Screen         Top and bottom / Side by side / One monitor each
    Frame rate     60
    Graphics       As now / Lighter for both
    Add player 2
    Back

(My calls: the split is on the monitor player 1's game is on. 60 frames a second for both unless changed here; player 1's own limit comes back afterwards. Music
and voices come from player 1's game and effects from both, with no choice for it any more.)

1. **Add player 2:** player 1's game shrinks to its half at once. The other half says "Player 2's game is starting" until the second game is there: about
   40 seconds, longer the first time. Player 1 can use the lobby meanwhile.
2. Whoever has a controller is asked to press a button on it: that one is theirs.
3. Player 2 stands in the lobby like anybody else, picks a character and view, and sets Ready. Start works as it does online.
4. The line now says **Remove player 2**. That closes player 2's game (it asks first) and gives player 1 the whole screen back.

**Host a session** gets a line **Split screen**: it opens an Invite only session and then this page. (My call: the Co-op page itself has no room for another
line. In The Mercenaries' lobby, which is one line longer, "Add a player on this PC" is the first line of the Invite page.)

## When the screen is split (added 2026-12-26)

The owner, the same evening: "for co op I don't think cutscenes or the main menu and pause menu should be split screen just when actual gameplay is
happening." And a little later: "maybe pause menus should be separate but keep cutscenes and main menu the same screen." So the screen is split while both of
you are playing, pause menus included, and whole for the rest. This replaces step 1 above (player 1's game no longer shrinks when player 2 is added).

| What happens | What the screen shows |
|---|---|
| Both play, or one plays while the other is in a scene of their own | Split |
| Main menu, co-op lobby, loading, player 2's game opening or coming back | Player 1's game, whole |
| A cutscene that both are in | Player 1's game, whole |
| Pause menu, bag, map, the Duke's shop | Split: it's in that player's half, and the other one plays on, as online |
| One of you is at the main menu while the other plays on | Split (the one who plays has to see) |

My calls that follow from it:
- **Player 2 is Ready by themselves** on this PC: their own lobby isn't on the screen. Player 1's lobby has the line **Player 2's character**; it shows player
  2's lobby on the whole screen, for player 2's controller, until they pick Ready.
- Player 2's game goes past its title screen by itself. If it has a question of its own, it gets the whole screen until it's answered (their half, while
  player 1 plays). Not before player 2's controller is there, and **player 1 can always take the screen back with Esc or B**; the picture says so.
- Player 2 at the main menu while player 1 plays: their game goes in by itself after a fresh start. If nothing begins for 8 seconds, or they went to the
  menu themselves, they get their half and decide for themselves (nobody waits unseen).
- Bringing player 2 back can fail: their seat stays, with the reason, until player 1 removes them.
- "Press any button on your controller" for player 2 shows in player 1's lobby.
- **A game that isn't on the screen doesn't listen to its player's buttons,** so nothing is picked unseen. That goes for cutscenes too: Skip is in a menu player 2 couldn't see, so player 1's Skip counts for both.
- One monitor each: nothing changes, each game always has its own monitor.

## Rules

- **Player 1 plays on their normal saves,** exactly as they do online. Nothing is copied or moved, and their game folder isn't changed.
- **Player 2 has their own save folder** (`win64_save_split2`) and their own notes in their copy of the game. They're treated as an online guest: a
  co-op save at the first typewriter, and "you have no save" rules as online.
- **Up to four players in all.** A player on this PC takes a seat like any other. When the session is full, the line says so.
- **One extra player per PC.** (My call: a third game on one PC needs about 12 GB more.) Two PCs with two players each is fine.
- **Everyone in the session needs this version** once somebody adds a local player. If someone has an older one, the line says who, and nothing starts.
  Sessions without a local player work with v0.7.0 as before.
- **Works without friends and without internet.** If Steam can't open a session, the Split screen line makes one for the two of you only.
- **Only from the lobby at the main menu.** Adding someone in the middle of play isn't in this version. (My call.)
- **Player 2's name** is "<player 1's Steam name> (2)" for friends online, "Player 2" on this PC. (My call.)
- **The world is shared as online.** The two on one PC get no special treatment in the game: doors, enemies, items, votes and Tougher enemies count them
  as two players.

### Joining someone else's session with player 2 already here

**Both of you go in, or neither** (my call). The session needs two free seats, and everyone in it needs this version. Quick join and Search show only sessions
with room for two then. If the last seat goes while you're joining, or someone there has an older version, both stay out and the page says why.

### When something closes

| What happens | What follows |
|---|---|
| Player 2's game closes or crashes | Player 1 gets the whole screen back, also in play. In play, their line in the pause menu's Session page is **Bring player 2 back**. Their seat is kept until player 1 removes them or leaves (my call) |
| Player 1 leaves the session, or the online host does | The two on this PC stay together, with player 1 as player 2's host. In play both go on from where they are (my call) |
| Player 1's game closes or crashes | Player 2's game is closed after 10 seconds. Its progress is what it last saved, as online |
| The helper (below) stops | Both games go on, and player 1's game starts it again |
| Player 2's game isn't ready in time | It's closed, player 1 gets the whole screen back, and the lobby says why |

**Remove player 2** is in the lobby and in the pause menu's Session page.

**Player 1's game always gets back** its window place and size, frame, frame rate, picture shape, HDR, graphics and controllers. What was there
before is written down when player 2 is added, so it is also put back at the next start if the game died while it was half size.

## How

### 1. The running game goes to half the screen and back

Tested 2026-12-26 on a running test game, at the menu and in play: 2560x1440 to 2560x720 and back, no restart, picture filled and not stretched, still
right after 20 seconds.

`coop8_split.lua` works today only in a copy with a marker file, decided as it loads. It needs two roles:

- **Player 2** (a copy with the marker): as now, own save folder and the write guard.
- **Player 1** (the normal game): off until player 2 is added, then picture, frame rate, controller and sound as now; off again when player 2 goes. **It never
  touches the save folder in this role.** Hooks go in at the first use, so a game that never uses split screen has none of them.

**Full screen, tested the same day:** a game started in full screen goes to a window, to half and back to full screen without a restart. Going back works only while
the game is the program in front: forced on a window behind others, the game got stuck resizing itself. So it goes back to full screen once it is in front.

### 2. The helper

`split-screen.ps1` without its window. The installer puts it in the game folder, under `reframework/village-coop`, and player 1's game starts it hidden
through the plugin. Tested 2026-12-26 from a running full-screen game: no busy pointer, and
the game kept the keyboard. The helper ends when player 1's game does, since Steam shows the game as running until then. It:

- makes and updates player 2's copy (hard links, about 250 MB of its own), and gives it player 1's settings file the first time,
- starts and closes player 2's game, and never starts, closes or changes player 1's,
- places both windows, and puts player 1's back,
- says what it is doing in a small file, which the lobby shows ("Making player 2's copy of the game...").

What goes: the window, `Split screen.cmd`, player 1's copy, copying the normal saves, and "Copy my normal saves again". Player 2's system file still comes from
player 1's normal saves (read only). The helper hands it to Steam in a process of its own, as v0.8.0 does.
Tested 2026-12-26 with a game open: Steam took it, that game kept its connection, and no save changed. Making the copy while the game's files are in use works too. Uninstall removes the helper and player 2's copy, except the notes that belong to player 2's saves.

On Linux and Steam Deck the helper isn't installed, and without it the lines aren't shown.

### 3. Player 2 in the session

**Their number.** Both games run on one Steam account, and everything in the mod knows players by their Steam number. Player 2 gets player 1's number with the
"instance" part one higher (+ 2^32): unique, the same in every game, and still a valid number for the mod's checks. It is never given to Steam. It starts
with 7656120, so the bug report has to hide those numbers too, as it does the ones with 7656119.

**On this PC** the two plugins talk over 127.0.0.1, as in v0.8.0. Player 2's plugin never uses Steam's network. Tested 2026-12-26: with a second game open on
the same account, all of 265 packets player 1's game sent over Steam in ten seconds came back to it.

**In the lobby** Steam sees one member. Player 1's member data also carries player 2's: name, look, view, ready, difficulty. Every plugin that reads the members
makes a second player of it. Player 2's plugin gets the whole session (members, host, chapter, what to play) from player 1's and shows the same lobby; its own
choices go back the same way.

**Seats.** The host decides, so two people can't take the last one. A guest asks through their member data, the host answers in the lobby's data and lowers
Steam's member limit by one for each local player; that is undone when they go.

**Versions.** The lobby's member data already says which version each player has. With a local player in it, the lobby's own version text changes, so older
games can't join until they are gone. This version looks for and accepts both texts, in Quick join, Search and codes.

### 4. Player 2 and the friends online

Player 1's plugin passes packets on. A packet to or from a player 2 goes in an envelope: a new four-letter mark, who it's from, who it's for, reliable or
not, then the packet as it is today.

- A friend's plugin sends player 2's packets to player 1's Steam number, in an envelope. Player 1's plugin hands them to player 2's.
- Player 2's plugin sends everything for friends to player 1's plugin, which sends it on over Steam.
- The rest of the mod sees four players with four numbers, as today. Packets between two people who have no local player are unchanged, byte for byte.
- Steam holds back unreliable packets over 1200 bytes, so what goes in an envelope is cut smaller by the envelope's size.
- Only members of the session are passed on, only between the envelope's own sender and receiver, and an envelope inside an envelope is dropped.

Player 1's connection carries about twice as much as now. The plugin works on its own thread, so loading screens in player 1's game don't hold player 2 up.

## Order, testing and release

Two parts, each released by itself (my call).

**Part one: the same PC, released as v0.8.0** in place of the unreleased one, with its two fixes (Shadows of Rose from the lobby, Continue for guests).
1. Numbers for the two players, and a session that can be switched on in a running game.
2. The two roles in `coop8_split.lua`, with everything put back. Test: every setting before and after, also after killing the game half way.
3. The helper: today's launcher tests, minus what goes, plus "never touches player 1's game or saves".
4. The lobby lines and the session for two. New game, Continue, Rose and The Mercenaries, as v0.8.0's tests do.

In part one the line shows only while nobody online is in the session, and nobody online can join while player 2 is there.

**In between: one check with the friend.** The Steam test above only covers packets from player 1's own account. Whether a *friend's* packets still reach player 1's
game while a second game is open can only be seen with a second Steam account. The owner and their friend play a normal session for a few minutes while a second
game is open and then closed on the owner's PC. If the friend's packets go astray, part two needs another way in, and that is a new design question.

**Part two: with friends online**
5. Numbers, seats, joining together and versions: plugin tests with made-up lobbies, including two guests asking for the last seat.
6. The envelope: plugin tests, then three and four test games in both shapes (2 + 1 and 2 + 2), over the test link with delay and loss.
7. All the usual suites, to show online play without a local player is unchanged.

**Only people can test:** real controllers, unplugging one, vibration, and part two over Steam. The test games share one Steam account, so they can't make a real
Steam session together.

## Not in this version

Three or four players on one PC, adding someone in the middle of play, Linux and Steam Deck, and an on-screen divider.
