# Split Screen from the Lobby, Part One (Same PC) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a player adds a second one on the same PC from the co-op lobby; their own game keeps running and shrinks to half the screen.

**Architecture:** player 1's normal game stays as it is until "Add player 2". Then `coop8_split.lua` changes picture, controller and sound live, CoopNet swaps its
Steam session for the existing `LocalLobby` over 127.0.0.1, and `split-screen.ps1`, now a hidden helper, makes player 2's copy, starts it and places the windows.
Removing player 2 undoes all of it.

**Tech stack:** REFramework Lua, C# (CoopNet.cs, .NET 10), Windows PowerShell 5.1.

**Spec:** `docs/superpowers/specs/2026-12-26-split-in-lobby-design.md`, part one. Part two (friends online) gets its own plan after the check with a friend.

## Global constraints

- Never write to `remote/win64_save`, and never set player 1's save folder. The mod's own files are the only ones written in the real game folder.
- A game that never adds a player has no split-screen hooks, no helper and no changed setting. Online play and `CoopNet.Version` `"0.90"` stay as they are.
- In part one the lines show only while nobody online is in the session, and nobody online can join while player 2 is there.
- The helper never starts, closes or changes player 1's game, except its window's place, size and frame. Only programs it started itself are closed.
- **No commits:** the owner says when. Each task ends with its tests green instead.
- `split-screen.ps1` is ASCII. Keep each file's line endings. `coop8_ghost.lua` takes no new locals.
- After naming a game type, field or method: `python -I dev/namecheck.py ../ref/re8-dump/slim.pkl`, 29 names not in the game is the expected count.
- One process at a time talks to the test games. Every test copy is muted. Saves are written only by the approved real-package run, into `win64_save_split2`.

## Shared names

| Name | What |
|---|---|
| player 2's number | player 1's Steam number + 2^32 |
| `coopnet_command.txt` | new: `split helper` (start it if it isn't running), `split on`, `split off` |
| `coopnet_status.txt` | new: `splitHelper=1` when `reframework/village-coop/split-screen.ps1` is there and this isn't a copy; `split=1` while on |
| `data/coop8_split_want.txt` | player 1's game -> helper: `v=1 want=look/two/one inputs layout fps light id=<n> end=1`, one per line. `id` grows with every press |
| `data/coop8_split_helper.txt` | helper -> player 1's game: `v=1 id phase=idle/copying/starting/running/closed/failed msg monitors room rect1 rect2 time end=1` |
| `data/coop8_split_before.txt` | what player 1's game had: window mode, display mode, display type, frame rate, HDR, texture, shadow and upscaling settings, window place and frame |
| `coop8_split.txt`, `coop8_split_status.txt` | in player 2's copy, as in v0.8.0 |

## Review focus

1. Player 1's game is killed or crashes while half size. The next start puts everything back, and a second crash doesn't replace the "before" file with half-size values.
2. The PC's owner clicks another program while the game goes back to full screen. It waits until the game is in front, and never gets stuck.
3. "Add player 2" and "Remove player 2" pressed quickly one after the other, or Remove while the copy is still being made.
4. Player 2's game closes by itself in play. Player 1 has the whole screen at once, their own controller works, and "Bring player 2 back" links them again.
5. The game folder has a space, `'` or non-English letters in its path, and the helper still starts.

---

### Task 1: Two players' numbers, and a local session that is switched on and off

**Files:** Modify `reframework/plugins/source/CoopNet.cs`. Test: `dev/cstest/Program.cs`.

**Produces:** `CoopNet.LocalId(ulong steamId, int player) -> ulong`; `new LocalLobby(int player, ulong baseId, string version, Action<byte[]> send, Func<double> clock)`;
`CoopNet.LocalPartyLines(int player, ulong baseId)`; the commands `split on` and `split off`.

- [ ] **Step 1:** Tests. `local_ids`: `LocalId(76561198000000001, 2) == 76561202294967297`, player 1's is unchanged, and both pass `ParseId`. The six `local_*` tests with a real
  base number: member rows, owner and `@P` lines carry these numbers, names stay "Player 1" and "Player 2". `scrub_second_player`: a report line with
  `76561202294967297` becomes `<steamid>`. `split_on_off`: a session hosting "friends" goes `on` (the Steam lobby is left, its presence is cleared,
  state is hosting, type `local`), then `off` (hosting "friends" again). With somebody else in the lobby, or as a guest, `on` is refused and nothing changes.
- [ ] **Step 2:** `cd dev/cstest && dotnet run -c Release`. Expected: these fail, the others pass.
- [ ] **Step 3:** Implement. `IsLocal` becomes "the config's local mode, or switched on". The switch runs on the IO thread: it ends the Steam session, lets go of the Steam
  peers, opens the UDP socket on 27791 (player 2 has 27792) and makes a new `CoopSession`. `off` closes the socket and hosts again with the earlier type, if there was one.
  The switched-on mode is never saved to `coopnet_config.json`, and a plugin start always begins with it off. A port in use answers `split: port in use` and changes nothing.
- [ ] **Step 4:** Step 2 again. Expected: ALL PASS.
- [ ] **Step 5:** `name_of` in `coop8_lobby.lua` takes the name from the session's members in place of ids "1" and "2". Test in `t_split_lobby.lua`, which gets the new numbers.
- [ ] **Step 6:** In two test games, A ordinary and B a player 2 copy: `split on` in A links them within 5 s, `split off` brings A's Steam lobby back. Expected: `coopnet_session.txt`
  says so, and A's config file is byte for byte the same.

### Task 2: Player 1's game goes to half the screen and back

**Files:** Modify `reframework/autorun/coop8_split.lua`. Test: `dev/bottest/snip/t_split_rules.lua`, create `dev/bottest/t_split_live.py`.

**Consumes:** nothing from Task 1. **Produces:** `coop8_split_begin(cfg)`; `coop8_split_end()`; `coop8_split_on() -> bool` (player 2's copy, or begun);
`coop8_split_player() -> 1|2|nil`; `coop8_split_before_text(t)` and `coop8_split_before_read(text) -> table|nil`; `coop8_split_back_step(now, before, front) -> list of settings to write`.

- [ ] **Step 1:** Pure tests: the before-text there and back, broken or without `end=1` -> nil. `back_step` leaves out the full-screen window mode while `front` is false and has it
  once true. `begin` twice keeps the first "before". A player 1 role never calls the save folder's functions (the calls are recorded, none expected).
- [ ] **Step 2:** `python -X utf8 dev/ruletest.py split t_split_rules`. Expected: FAIL (no such function).
- [ ] **Step 3:** Implement the two roles. Save folder and write guard stay with the marker file only. Picture, camera, controllers and sound run while "on" in either role; hooks
  are placed at the first `begin`. `begin` writes the before-file (never over an existing one), sets window mode Normal, then the display type. `end` puts everything back,
  reads it again to check, and only then deletes the file. A game that starts with a before-file and isn't "on" does the same.
- [ ] **Step 4:** Step 2 again: PASS.
- [ ] **Step 5:** `t_split_live.py` on copy A, from each of: window, borderless, full screen; at the menu and in play. It reads all settings, `begin`, window to half (`winplace.py`),
  reads, `end`, reads. Expected: half is 2560x720 with aspect 3.5556, and afterwards every setting equals the first reading, the device in the game's merged pad too.
- [ ] **Step 6:** The same with the game killed while half size, twice in a row, then started: every setting equals the first reading, and the before-file is gone.
- [ ] **Step 7:** Hooks: a game that never began has none (`coop8_split_pad_hook` and `coop8_split_sound_hook` are nil).

### Task 3: The helper

**Files:** Modify `split-screen.ps1`, `reframework/plugins/source/CoopNet.cs`. Delete `Split screen.cmd`. Test: `dev/test_splitscreen.py`, `dev/cstest/Program.cs`.

**Consumes:** the files of "Shared names". **Produces:** `split-screen.ps1 -Do serve -GameDir <dir> -GamePid <pid>`, `-Do remove`; the command `split helper`.

- [ ] **Step 1:** Tests, with the fake game the file already has. *Serve:* `look` answers monitors and free memory and makes nothing; `two` makes player 2's copy only, hands over the
  system file, starts player 2, places both windows; `one` closes player 2 and puts player 1's window back. *Player 1:* its process and folder are untouched after every step
  (`untouched()`), and `win64_save` is only read. *Ends:* player 1's process gone -> player 2 closed after 10 s and the helper ends; the helper killed and started
  again -> it takes over the player 2 that is running, without a second one. *Quick presses:* `two`, `one` while copying -> no game is started. *Failures:* no NTFS, Steam not
  signed in, a foreign folder in the way, the mod not starting -> `failed` with a sentence that doesn't mention Start or a .cmd. A second helper for the same game ends at once.
- [ ] **Step 2:** `python -I dev/test_splitscreen.py`. Expected: the new ones fail.
- [ ] **Step 3:** Implement. What goes: the launcher window, saved choices, player 1's copy, copying the normal saves with their backups and notes. `Update-Copy` leaves out
  `reframework/village-coop`. The "no game running" checks become "player 2's isn't running".
- [ ] **Step 4:** The words in the other half: one black borderless window over player 2's half, "Player 2's game is starting" and the current step, never activated, gone when player
  2's window is in its place or on failure. Test: it exists while starting, and the window in front stays the same.
- [ ] **Step 5:** `split helper` in the plugin: `ProcessStartInfo` with `ArgumentList` (so paths need no quoting), `CreateNoWindow`, one at a time. Test in cstest with a path that has a space, `'` and `é`.
- [ ] **Step 6:** Step 2 and `dotnet run -c Release` again: all pass.

### Task 4: The lobby and the pause menu

**Files:** Modify `reframework/autorun/coop8_split.lua`, `coop8_lobby.lua`, `coop8_menu.lua`. Test: `t_split_rules.lua`, `t_split_lobby.lua`, `dev/bottest/pack_menu.py`.

**Consumes:** Tasks 1 to 3. **Produces:** `coop8_split_step(st, want, helper, now) -> st` with `st.phase` = `off/starting/on/lost/failed`; `coop8_split_can_add(s) -> bool, reason`; `coop8_split_page(menu)`.

- [ ] **Step 1:** Pure tests for `coop8_split_step`: Add -> `starting`, half size at once; helper `running` -> `on`; `closed` -> `lost`, whole screen, session stays local; `failed` ->
  whole screen, session as before, the sentence kept; Remove -> `off`. The helper silent for 10 s -> started again, three times, then `failed`. Answers with an older `id` are ignored.
- [ ] **Step 2:** Tests for the lines. A host alone has "Add a player on this PC" between Invite and Leave, at most seven lines with Back. In The Mercenaries' lobby it is the first line of the Invite
  page. It isn't there for a guest, without `splitHelper=1`, or in player 2's copy. With a friend in the session it says "Not while friends online are in the session". While on: "Remove player 2" (a second page
  asks), no Invite, no Leave. The page has Player 1, Player 2, Screen, Frame rate, Graphics, "Add player 2", Back; both on the keyboard can't be picked; "One monitor each" only with two or more; under 12 GB free memory
  the hint says so. "Split screen" is on the Host page. In play the Session page has "Remove player 2", or "Bring player 2 back" when lost, within its six rows.
- [ ] **Step 3:** Run both. Expected: FAIL.
- [ ] **Step 4:** Implement. "Split screen" on the Host page opens the page itself; the session opens when Add is pressed, so it needs no Steam lobby. The page's choices are kept in `coop8_menu.json`.
- [ ] **Step 5:** Run both: PASS. Then with real keys through `pack_menu.py`: open the lobby, add, remove, and look at the pictures of both halves.

### Task 5: Installer, package, words

**Files:** Modify `install-village-coop.ps1`, `dev/build_zip.py`, `dev/test_installers.py`, `dev/bottest/start_pair.py`, `README.md`, `SYNC_STATUS.md`, `dev/release_notes_v0.8.0.md`.

- [ ] **Step 1:** Installer tests: Install puts the helper in `reframework/village-coop/`, an update replaces it, Uninstall removes player 2's copy and then the helper, and says what stays. The Linux package has
  no helper. The Windows zip has no `Split screen.cmd`.
- [ ] **Step 2:** `python -I dev/test_installers.py pkg`, `win` and `lin`, side by side. Expected: the new ones fail.
- [ ] **Step 3:** Implement, and rewrite the README's split-screen part and the release notes for the lobby. Steps 1 and 2 again: PASS.

### Task 5b: Split only while both play (added 2026-12-26, spec "When the screen is split")

- Rules, test first (t_split_rules): `coop8_split_screen(one, two, own)`, `_settle`, `_deaf`, `_at`, `_scr_word/_scr_take`, `_own`; want note `show=0|1|2`.
- Plugin (cstest local_lobby_two): member word "scr" in the local session. Lobby (t_split_lobby): "Player 2's character". Vote (t_vote_rules): one picture, one Skip.
- Helper (test_splitscreen.py screen): the game shown fills the monitor, the other is under it; no dark window then.
- Games (t_split_add.py add, pick, inplay; t_split_game.py): player 2's game gets into the lobby, Ready and into play with nobody pressing anything.

### Task 6: The whole thing

- [ ] **Step 1:** From the trial package (`COOP8_DIST=dist/next`) on a game folder of its own (`split_pack.py make`): Add from the lobby; New Game, Continue, Rose and The Mercenaries with both; Remove at the menu and in play.
- [ ] **Step 2:** The table "When something closes", each row for real: player 2 killed at the menu and in play, "Bring player 2 back", player 1 killed, the helper killed, a start that fails.
- [ ] **Step 3:** The normal saves and the installed game compared before and after (`split_pack.py check`). Expected: identical.
- [ ] **Step 4:** All suites in both games, three players, the menu suite, installers, `luacheck`, `namecheck`, cstest. Expected: as before this work, no new crash dumps.
- [ ] **Step 5:** A fresh reviewer reads the whole change with the spec and the review focus above. Fix what matters, each with a failing test first, then steps 3 and 4 again.
- [ ] **Step 6:** Notes, backup, write-up. Ask the owner about the commit, the release and clearing the test saves in the two split-screen folders.

**For people to try:** real controllers, unplugging one, vibration, and the game started from Steam with its overlay on (the test games start without Steam's launcher).
