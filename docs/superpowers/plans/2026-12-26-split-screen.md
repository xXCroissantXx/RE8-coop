# Split Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** two people play village-coop on one PC, each with half the screen, their own controls and their own saves.

**Architecture:** a launcher makes one private copy of the game per player (big files hard-linked), starts both and places the windows.
In each copy a new script, `coop8_split.lua`, sets the save folder, picture, controller and sound. CoopNet gets a `"local"` mode:
today's UDP link plus a stand-in for Steam's lobby behind the existing `ILobbySteam`, so the co-op lobby works as it does online.

**Tech stack:** REFramework Lua, C# (CoopNet.cs, .NET 10), Windows PowerShell 5.1 with Windows Forms.

**Spec:** `docs/superpowers/specs/2026-12-26-split-screen-design.md`

## Global constraints

- Never write to the real game folder or `remote/win64_save`. Only read them.
- `CoopNet.Version` stays `"0.90"`. Online behaviour stays as it is; every new script path does nothing without the copy marker.
- **No commits:** the owner says when. Each task ends with its tests green instead.
- A new `coop8_*.lua` goes into `$OurFiles` (install-village-coop.ps1), `OUR_FILES` (install-linux.sh) and `start_pair.py`'s copy list.
- Keep each file's line endings (`git ls-files --eol`). `coop8_ghost.lua` is at Lua's limit of 200 locals: add none.
- Run `python -I dev/namecheck.py ../ref/re8-dump/slim.pkl` after naming a game type, field or method: 29 names not in the game is
  the expected count.
- One process at a time talks to the test games. Real keys and mouse only through `botkeys.py`.
- Text players see: plain, short, the game's own font, nothing on the screen's edges.

## Shared names (every task uses these)

| Name | What |
|---|---|
| `reframework/data/coop8_split_copy.txt` | the marker in a copy: `player=1` or `player=2`. The same text is in `village-coop-split-copy.txt` beside `re8.exe` |
| `reframework/data/coop8_split.json` | the launcher's settings, written before each start and every 5 s: `{"v":1,"player":1,"players":2,"inputs":["keyboard","pad"],"fps":60,"light":false,"sound":"p1","time":<unix s>}`; `sound` is `p1` or `both` |
| `reframework/data/coop8_split_status.txt` | the script's answer, `key=value` lines: `ready=0/1`, `save=ok/wait/bad`, `pad=none/ask/have`, `time=` |
| `win64_save_split1`, `win64_save_split2` | the save folders under Steam's `remote` |
| ports 27791 and 27792 | player 1's and player 2's side of the link |
| copy folders | `<game folder> - split screen player 1` and `... player 2` |

## Review focus

1. A copy opened by hand, without the launcher: it must still use its split folder, never the normal saves, and say how to start it.
2. The launcher closed or crashed while playing: both games go on with the settings they have.
3. One game closed and started again in the middle: link, lobby and controllers come back without the other player losing theirs.
4. The game or mod updated between two starts: the copies follow, and each copy's own settings and notes stay.
5. A controller that drops out in a fight, and two controllers of the same model.

---

### Task 1: The save folder

**Files:** Create `reframework/autorun/coop8_split.lua`, `dev/bottest/snip/t_split_rules.lua`. Modify the three script lists,
`dev/bottest/run_tests.py`.

**Produces:** `coop8_split_on() -> bool` (this is a copy); `coop8_split_player() -> 1|2|nil`; `coop8_split_cfg() -> table|nil`;
`coop8_split_marker(text) -> 1|2|nil`; `coop8_split_read(text, now) -> table|nil` (nil when unreadable, `v` isn't 1, or older than 30 s);
`coop8_split_may_write(player, path) -> bool`.

- [ ] **Step 1:** `t_split_rules.lua`, pure: marker `"player=1"` -> 1, `"player=3"`, `""` and nil -> nil. `coop8_split_read` takes a good text
  aged 29 s, refuses 31 s, `v:2` and broken JSON. Once a game has taken good settings,
  `coop8_split_cfg()` keeps them when the file goes stale (the launcher closed while playing). `coop8_split_may_write(1, "./win64_save_split1")` is true; with player 2, with
  `"./win64_save"`, nil or `"./win64_save_split1/"` it is false.
- [ ] **Step 2:** Run `python -X utf8 dev/ruletest.py split t_split_rules`. Expected: FAIL (no such function).
- [ ] **Step 3:** Implement. With a marker, as the script loads: `set_SaveMountPath("./win64_save_split<player>")`. Hook
  `app.SaveLoadManager.SaveViaStart` (void, safe to skip) and skip it unless `coop8_split_may_write` agrees with `get_SaveMountPath` at
  that moment. This never depends on the JSON file. Model: `dev/bottest/snip/_splitguard.lua`. Without a marker the script hooks nothing.
- [ ] **Step 4:** Step 2 again: PASS. Add it to `run_tests.py` as `("t_split_rules", None, 0, None)`.
- [ ] **Step 5:** On a test copy with a marker and the save guard on: the path reads `./win64_save_split1`, and `StartSaveAuto` to slot 6 is
  let through by our gate and stopped by the guard. With the path set back to `./win64_save` by hand, our gate refuses.

### Task 2: Picture, frame rate, graphics

**Files:** Modify `coop8_split.lua`, `t_split_rules.lua`. Create `dev/bottest/t_split_picture.py`.

**Produces:** `coop8_split_view_fov(aspect, fov) -> number`.

- [ ] **Step 1:** Rule test: `coop8_split_view_fov(3.56, 51.3)` and `(1.78, 51.3)` return 51.3 unchanged; `(0.89, 51.3)` returns the vertical angle that
  shows 65 degrees across (71.2, within 0.2).
- [ ] **Step 2:** Run it: FAIL. Implement: vertical = `2*atan(tan(65/2)/aspect)` when the picture shows less than 65 degrees across. PASS.
- [ ] **Step 3:** In the game's update, four times a second: MainView `set_DisplayType(0)`; `via.Application.set_MaxFps(cfg.fps)` (30 to 120, never 0);
  with `light`, `set_TextureQuality(0)` and `set_UpscaleType(4)` once on the render config. Hook `set_FullScreenMode`, `set_HDRMode` and
  `set_WindowMode` on `via.render.Renderer` so they always get 0.
- [ ] **Step 4:** `t_split_picture.py`: at 1280x1440, 2560x720 and 2560x1440 the view's size equals the window's and the camera's aspect matches within
  0.01. The fps over 4 s is at most cfg.fps + 2. Screenshots of play, aiming, the pause menu and the bag in both halves; look at them.
- [ ] **Step 5:** Decide the wider camera from the side-by-side pictures: keep it only if the weapon in first person isn't stretched or cut off.
  Otherwise remove `coop8_split_view_fov` and its test, and note that in the spec.

### Task 3: Controllers

**Files:** Modify `coop8_split.lua`, `coop8_menu.lua` (`pad_buttons`), `coop8_gamemenu.lua` (`back_pressed`), `coop8_lobby.lua` (code digits),
`coop8_items.lua` (Tab, Shift). Create `dev/bottest/snip/t_split_pads_rules.lua`, `dev/bottest/t_split_pads.py`.

**Produces:** `coop8_split_claim(st, seen, inputs) -> st` (pure); `coop8_split_buttons() -> int|nil` (nil: not split screen, read as before);
`coop8_split_keys() -> bool` (true unless this player has a controller).

`st = { has = { [player] = device }, down = {} }`, `seen = { [device index] = buttons }`. A new press on a device nobody has goes to the lowest
player with input `pad` and no device. A device missing from `seen` is taken from its player.

- [ ] **Step 1:** `t_split_pads_rules.lua`: with inputs `{keyboard, pad}`, a press on 16 gives player 2 device 16. With `{pad, pad}`, 17 then 16 gives
  player 1 17 and player 2 16. A held button claims once. A second press on 17 changes nothing. When 17 disappears, only player 1 loses
  theirs, and the next new press, on 18, is player 1's. A button already down at the start doesn't claim until it is let go and pressed.
- [ ] **Step 2:** Run through ruletest: FAIL. Implement. PASS. Add to `run_tests.py`.
- [ ] **Step 3:** In a pre-hook on `app.HIDPadManager.doUpdate`: read `getConnectingDevices(i)`, step the claim, and set the merged pad's `Device` to this
  player's device, or `get_NullDevice` for a keyboard player and while asking. Claims count only while both games have said they're
  listening (event `splitpad <player> <claims so far>`, every second). If the counts differ for 3 s, both ask again; a player whose
  game never closed keeps their controller until then. Add the event word to `coop8_join.lua`'s ALLOW.
- [ ] **Step 4:** While asking, draw "Player N: press any button on your controller" in the middle of that half, in the game's font. For the player
  who isn't being asked yet: "Player 1 first."
- [ ] **Step 5:** `pad_buttons` and `back_pressed` use `coop8_split_buttons()` when it isn't nil. The key reads in the four scripts count only while
  `coop8_split_keys()`. In a controller player's game `app.HIDManager.get_isEnableKeyboardMouseInput` answers false.
- [ ] **Step 6:** `t_split_pads.py` on two copies with stand-in devices (`sdk.create_instance("via.hid.GamePadDevice", true)`, fed to the claim in place of
  the connected list): each game walks, turns, opens the map, and opens and leaves a Co-op page with its own device only, in the
  background too. Then a device drops and is claimed again.

### Task 4: The local link and lobby

**Files:** Modify `reframework/plugins/source/CoopNet.cs`, `dev/cstest/Program.cs`.

**Produces:** config `"mode": "local"` with `localPlayer` (1 or 2); `LocalLobby : ILobbySteam`; `static bool HasLobby` (Steam or local mode).

- [ ] **Step 1:** cstest `local_lobby_two`: two `LocalLobby` objects joined by an in-memory pipe and two `CoopSession`s. Player 1 hosts, player 2 joins, without
  a command. Player 1's state is `hosting`, player 2's `joined`. `self` and `owner` are `1`/`1` and `2`/`1`. Both list two members, named "Player 1" and
  "Player 2". `session me look chris` and `ready 1` from player 2 reach player 1, and `session data game merc 3` reaches player 2.
- [ ] **Step 2:** cstest `local_lobby_gone_and_back`: after 5 s without packets from player 2, player 1 is still `hosting` with one member; they come back and it's
  two. After 5 s without player 1, player 2 is `joining`, not `failed`, and `joined` again when they return. `session leave` is ignored.
- [ ] **Step 3:** cstest `local_party_lines`: `PartyLines` in local mode names `1` and `2`, never an address. `local_save_folder`: `SaveDirFor("local", 2)` ends in
  `win64_save_split2`, and `SaveDirFor("steam", 0)` in `win64_save`.
- [ ] **Step 4:** Run cstest: the four FAIL. Implement. Lobby and member data go over the UDP link as `"R8L1"` + UTF-8 `key=value` lines, sent on change and every 0.5 s.
  `ApplySessionLink` stays Steam only. `SaveFiles()` and the save backups use `SaveDirFor`. Steam presence, invites and searches are never sent in this
  mode. Expected: ALL PASS.
- [ ] **Step 5:** Two test copies in local mode at the main menu: `coopnet_session.txt` says hosting and joined within 5 s, and the castle hall lobby shows both.

### Task 5: The lobby's pages in split screen

**Files:** Modify `coop8_lobby.lua`, `coop8_gamemenu.lua`, `coop8_pausemenu.lua`. Create `dev/bottest/snip/t_split_lobby.lua`, `dev/bottest/t_split_game.py`.

**Consumes:** `coop8_split_on()`, session `type == "local"`.

- [ ] **Step 1:** `t_split_lobby.lua` (session faked as local): the main menu's co-op page has no line named Leave session, Invite a friend, Quick join, Search
  sessions, Host a session, Invites or Join a friend, neither hosting nor joined. With the other game gone it shows "Waiting for player 2" (or 1).
  The pause menu's page has none of them either. With a Steam session every one of those lines is there as today.
- [ ] **Step 2:** Run it: FAIL. Implement. PASS. Add to `run_tests.py`.
- [ ] **Step 3:** At the main menu a split-screen game opens the lobby by itself once, as soon as the session is on and controllers are claimed.
- [ ] **Step 4:** `t_split_game.py`, two copies with the save guard on: New Game, Continue, quit to the menu and start again, Mercenaries, Rose. Player 2 has no story saves
  the first time and joins through the no-save way; their first typewriter save is let through by the co-op save's rules.

### Task 6: Sound

**Files:** Modify `coop8_split.lua`. Create `dev/bottest/t_split_sound.py`.

- [ ] **Step 1:** Find how the game applies its own music and voice volumes (`app.GameOptionManager`, option `VolumeBGM` in `app.GameOptionDefineNames`; `WwiseManagerApp.DefaultVolumeDialog`),
  reading the live objects.
- [ ] **Step 2:** `t_split_sound.py`: with `sound = "p1"`, player 2's applied music and voice volumes are 0 and effects unchanged; with `both`, all three as in the options.
  The saved options are never changed. Run: FAIL.
- [ ] **Step 3:** Implement by applying the volumes, not by saving options. PASS. If the game offers no way to apply them apart from saving, the launcher mutes player 2's game
  in Windows' mixer instead (the way of `mute_bots.ps1`), and the spec says so.

### Task 7: The launcher's file work

**Files:** Create `split-screen.ps1`, `Split screen.cmd`, `dev/test_splitscreen.py`.

**Produces** (PowerShell; `split-screen.ps1 -NoWindow -Do <prepare|saves|check|remove> -GameDir <dir> -TestRemote <dir>` for the tests): `Find-Game`, `Test-Ready`, `Update-Copy $n`,
`Copy-Saves [-Again]`, `Register-SteamFiles`, `Write-Settings $n`, `Remove-Copies`.

- [ ] **Step 1:** `test_splitscreen.py` against a made-up game folder and `remote` folder, each a named check:
  - `prepare` makes both copies. `.pak`, `re8.exe`, the `.dll`s and `dlc` are the same file on disk (link count up); `config.ini`, `shader.cache` and `reframework` are separate files.
  - Both markers, `steam_appid.txt` = 1196590, `coopnet_config.json` in local mode, and `config.ini` with `WindowMode=Normal`, `VSync=false`, `HDRMode=false`.
  - Every file of the real game folder and `win64_save` hashes the same before and after every command.
  - A second `prepare` keeps a copy's changed `config.ini` keys and `reframework/data` notes, and replaces a mod script or `.pak` that changed in the real folder.
  - A folder with a copy's name but no marker is refused and not touched.
  - `saves`: folder 1 gets every save, folder 2 only `data00-1.bin`. A second run changes nothing. `-Again` backs up folder 1 first, then copies anew.
  - `check` refuses, each with its own sentence: no mod, Steam not running, another drive type without hard links, Village running, both players on the keyboard.
  - `remove` leaves only `reframework/data` and the markers in each copy, and the save folders whole.
- [ ] **Step 2:** Run it: FAIL. Implement. PASS.
- [ ] **Step 3:** `Register-SteamFiles`: a short child process gives each copied file to Steam (`FileWrite`, as `dev/bottest/split_steamlist.py`). It takes only names matching
  `win64_save_split[12]/data*.bin`, and only while no Village runs. Test the name rule with bad names; then for real on the test folders: the count Steam lists goes up by the files copied.
- [ ] **Step 4:** The account is the one signed in (`HKCU:\Software\Valve\Steam\ActiveProcess`, `ActiveUser`). With nobody signed in: "Start Steam and sign in, then press Start."

### Task 8: The launcher's window and running the games

**Files:** Modify `split-screen.ps1`, `dev/test_splitscreen.py`.

**Produces:** `Get-Rects $layout $bounds` -> two rectangles; `Start-Player $n`; `Stop-Players`.

- [ ] **Step 1:** Tests for `Get-Rects` on 2560x1440: top and bottom `0,0,2560,720` and `0,720,2560,720`; side by side `0,0,1280,1440` and `1280,0,1280,1440`; an odd height of 1081 leaves no gap and no
  overlap; a monitor each uses both monitors' full bounds. FAIL, implement, PASS.
- [ ] **Step 2:** The window as in the spec's sketch. Choices kept in `%LOCALAPPDATA%\village-coop\split-screen.json`. "Copy my normal saves again" asks first. "Put a shortcut on the desktop" makes one.
- [ ] **Step 3:** Start: check, copies, saves, Steam, settings, then player 1's game, then player 2's once the first says `ready=1`. Each start sets `SteamAppId`. Windows get no frame and their rectangle, again
  whenever they differ. A controller player's window gets `WS_EX_NOACTIVATE`; the keyboard player's comes to the front once.
- [ ] **Step 4:** Room check: under 12 GB of free memory and page file per game, it warns, offers Lighter graphics, and lets them go on.
- [ ] **Step 5:** Stop asks both windows to close, and ends only the games it started, by process id, after 10 s. A closed game: "Player 2's game has closed. [Start it again]".
- [ ] **Step 6:** Closing the launcher while games run asks: close them too, or leave them running.

### Task 9: Package, installer, documents

**Files:** Modify `dev/build_zip.py`, `dev/test_installers.py`, `install-village-coop.ps1`, `dev/package` texts, `README.md`, `SYNC_STATUS.md`.

- [ ] **Step 1:** Extend `test_installers.py`: the Windows zip has `Split screen.cmd` and `split-screen.ps1`, the Linux one doesn't. Uninstall calls the launcher's `remove` and says where the saves are.
  A copy folder without our marker survives. FAIL, implement, PASS. Installer totals go up only by the new checks.
- [ ] **Step 2:** README: a "Split screen" part (what's needed, how to start, whose saves, known limits, two games' memory), and the credit to re7mp. Check that `LICENSE.molded-together` covers its code; if not, add its license text.

### Task 10: The whole thing

- [ ] **Step 1:** From the unpacked package with the real launcher, from this PC's own game folder: Start, lobby, New Game, 5 minutes of play by the bots, Stop, Start again, Continue. The real game folder
  and the 7 normal saves hash the same. No crash dump. **The copies here have no save guard: this is the first run that saves by itself, so back up all saves first.**
- [ ] **Step 2:** Kill the launcher in play; kill player 2's game in play and start it again; open a copy by hand.
- [ ] **Step 3:** `night3.sh` on the finished code in the background: 0 FAIL. Online co-op unchanged: menu suite 10/10, installers, namecheck 29.
- [ ] **Step 4:** Fresh reviewer over the whole change, with the Review focus above. Fix what's Critical or Important, test first.
- [ ] **Step 5:** Clear the save test's leftovers in `win64_save_split1` and `2` (ask the owner first: it also removes them from Steam Cloud).
- [ ] **Step 6:** Send the owner the pictures and a short list only they can test: two controllers, keyboard plus controller, unplugging one, vibration.
