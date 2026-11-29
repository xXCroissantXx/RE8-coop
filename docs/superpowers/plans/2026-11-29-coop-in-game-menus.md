# Co-op in the game's own menus, with sessions: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a native "Co-op" line in Resident Evil Village's main menu and pause menu that opens the co-op pages in the
game's own list; sessions a host opens as Public, Friends only or Invite only (Steam lobbies); the session host's
Start (Continue / Load Game / New Game) starts both games; then release v0.4.

**Architecture:** `coop8_gamemenu.lua` drives the game's own `via.gui.ScrollList` in `app.GUIMainMenu` and
`app.GUIPauseMenu` (the Co-op line in the hidden spare slot; "pages" swap the list's texts). CoopNet.cs gets a
session core (`CoopSession`, Steam lobbies behind an `ILobbySteam` interface so `dev/cstest` can drive it with a fake),
driven by `session ...` lines in `coopnet_command.txt` and reported in `coopnet_session.txt`, `coopnet_sessions.txt`,
`coopnet_invites.txt`. `coop8_lobby.lua` reads those, builds the session pages and the start-together logic.
`coop8_join.lua` gets a forced role (the lobby owner hosts).

**Tech Stack:** REFramework Lua; CoopNet.cs (C#, REFramework plugin, P/Invoke into the game's `steam_api64.dll`,
interfaces `SteamMatchMaking009` / `SteamUtils009`, both named in re8.exe); .NET 10 SDK for `dev/cstest`; bot copies
A/B (`dev/bottest/v8bots.py`).

**Spec:** `docs/superpowers/specs/2026-11-29-coop-in-game-menus-design.md` and
`docs/superpowers/specs/2026-11-29-coop-matchmaking-design.md`. The second one wins where they differ: no
"Start: Chapter"; the session's host is the lobby owner (not "whoever presses Start"); a guest ahead of the host is
told to load a save from the host's chapter (the playtest showed a new game + chapter jump doesn't load the map).

**Branch:** `release-v0.4`, from `playtest-fixes` (8eb4f61) plus `359311d` (the `.superpowers/` ignore). The final
review fixes for `playtest-fixes` land on `release-v0.4` too.

## Global Constraints

- Every hook body is `pcall`-wrapped; on any error the hook does nothing and the game's menu behaves unmodified.
- Never SKIP a hooked method that returns an object; skipping is allowed only on void methods (project rule).
- Scripts use a generation guard: `local GEN = (coop8_<name>_gen or 0) + 1; coop8_<name>_gen = GEN`, and every
  callback returns at once when `coop8_<name>_gen ~= GEN`.
- No art or files copied from the game; only the game's own interface objects, driven at runtime.
- No dev tools in the shipped `reframework/`; test snippets live in `dev/bottest/snip/`, the C# tests in `dev/cstest/`.
- Saves stay blocked in the bot copies; never test in the owner's game. Keys go only to bot windows, only after the
  owner has been idle 60 s (`start_pair.idle_seconds()`); prefer no-key paths (`load_nokeys.lua`, `tps_continue.py`).
  Bot tests may create lobbies on the owner's Steam account (approved); tests use Invite only unless a test needs
  Public, and every test leaves its session.
- Exact copy: line "Co-op"; session types "Public", "Friends only", "Invite only"; ask-first text (New Game only):
  "Start a new game with <host>? Your autosave will be replaced."; guest ahead: "Your save is in a later chapter
  than <host>'s. Load a save from <chapter> to play together."; guest behind: "<host> is in <chapter>: play on to
  catch up."
- Lobby: `CreateLobby(type, 2)`, types Private 0 = invite, FriendsOnly 1 = friends, Public 2 = public. Metadata
  `coop8` = `1`, `ver` = CoopNet's `Version` (bumped to `0.80`), `host` (Steam name), `hostid`, `chapter`, `mode`
  (`fps` / `tps` / `-`). Public search filters: `coop8` = `1`, `ver` = ours, a free slot, worldwide, 20 results.
- Rich presence while hosting: `coop_re8_lobby` = `<lobby id> <public|friends|invite> <members> <mode> <chapter>`
  (chapter last, may hold spaces, `-` when unknown); `coop_re8_to` = the ids the host invited. Cleared on leave.
- Session links: while a session is active, CoopNet links only to the session's other member (host: the member;
  guest: the owner), ignores party lists, and never writes session peers into `coopnet_config.json`. When the
  session ends, the configured friends come back (`RebuildSlots`). Links change only in `steam` mode (the bots run
  `udp`; their lobbies still work).
- Events: `lobbystart <kind> <detail> <stamp>`, kind `continue`, `load`, `new`; detail `-`, the slot, or the
  difficulty; stamp = the host's `os.time()` and a counter. Sent only after the host committed, never on the press.
- Commands to CoopNet go through one queue (`coop8_net_command`): the next line is written only once CoopNet has
  consumed (deleted) `coopnet_command.txt`, so two quick commands never overwrite each other.
- Line endings kept per file (LF: ghost, world, gimmicks, README, plans/specs; CRLF: enemies, items, join, story,
  weapons, SYNC_STATUS; check `coop8_menu.lua`, `CoopNet.cs` before the first edit).

## Review Focus

1. The game re-runs `setupScrollList` (language change, re-show after a sub-menu): the Co-op line must still be
   there exactly once, never doubled.
2. Mouse hover and click on the Co-op line and on page lines behave like the game's lines (hover moves the
   cursor, click decides), including after a page swap changes `ItemCount`.
3. Pressing the game's cancel/back on a co-op page returns to the game's own list, not out of the main menu.
4. The host backs out of the game's load screen or difficulty choice: no `lobbystart` is sent.
5. `lobbystart` arrives while the guest is already in play: ignored with one message, the guest's game is never
   pulled out; a `lobbystart` from before the guest joined the session is never acted on.
6. Steam answers a session command with a failure or never (no network, lobby gone, full): `coopnet_session.txt`
   says `state=failed` with the reason within 15 s, the menu shows it, nothing is stuck "joining".
7. The host leaves (or quits) while a guest is in the session: the guest's session ends and its link closes; a
   stranger never stays linked after the session is gone, and never learns the host's configured friend.
8. A session from another mod version is never listed or joinable.

Each line has a test in the task that owns the code (marked "RF1".."RF8").

---

### Task 1: Measure the menus in game (facts the other tasks depend on)

Status: steps 1-3 done before the playtest (ledger: a 7th line "Co-op" shows in the game's style when the list is
rebuilt with `ScrollList.ItemMax` 7; `set_ItemCount` alone breaks the texts; Enter =
`GUIManager.isInputRequested(3786011693, driver)`; Enter on the extra line runs no game handler).

**Files:**
- Create: `dev/bottest/snip/menu_facts.lua` (exists, uncommitted)
- Modify: `SYNC_STATUS.md` (new section "## Game menus (2026-11-29)")

**Interfaces:**
- Produces, recorded in SYNC_STATUS.md: the pause menu's spare slot (yes/no, name, how many lines fit); the mouse
  decide path; whether `ItemCount` above the GUI items scrolls; the help line's Text element.

- [ ] **Step 4:** Decide lines by mouse click in bot B (idle-gated) and read `coop8_menu_facts.txt`. Expected: the
  deciding method and index logged.
- [ ] **Step 5:** Load bot B into the game, open the pause menu (`app.GUIPauseMenu`), run the facts snippet again.
- [ ] **Step 6:** Write the facts into SYNC_STATUS.md; commit `menu_facts.lua` and SYNC_STATUS.md
  (`git commit -m "Game menus: measured facts for the in-game co-op line"`).

### Task 2: `coop8_gamemenu.lua`: the Co-op line and pages in the game's list

**Files:**
- Create: `reframework/autorun/coop8_gamemenu.lua`, `dev/bottest/snip/t_gamemenu.lua`
- Modify: `dev/bottest/start_pair.py` (`prepare()` file list)

**Interfaces:**
- Consumes: Task 1's facts.
- Produces:
  - `coop8_gamemenu_register(menu, root_page_fn)`: `menu` is `"main"` or `"pause"`; `root_page_fn()` returns the
    page that the Co-op line opens.
  - A page is `{ title = string, lines = { { label = string|fn, value = nil|string|fn, hint = string|fn,
    run = fn(now) } ... } }`; a page may also have `on_show = fn()` (called each time it is shown).
  - `coop8_gamemenu_open(menu, page)` pushes a page; `coop8_gamemenu_back(menu)` pops; popping the last page
    restores the game's own list. `coop8_gamemenu_refresh(menu)` re-reads labels and hints (called 2 times a
    second while a page shows).
  - `coop8_gamemenu_state(menu)` returns `"game"` or `"page"`; `coop8_gamemenu_lines_max(menu)` the lines a page
    can show.

- [ ] **Step 1: Write the failing test** `t_gamemenu.lua` (bot B at the main menu), PASS/FAIL lines:
  - after load: the game's 6 lines plus one "Co-op", exactly once;
  - after calling the main menu's `setupScrollList` again twice: still exactly one "Co-op" (RF1);
  - `coop8_gamemenu_open("main", {title="T", lines={{label="A"},{label="B"}}})`: `ItemCount` 2, texts "A","B";
  - `coop8_gamemenu_back("main")`: 6 game lines + "Co-op", `coop8_gamemenu_state("main") == "game"`.
- [ ] **Step 2:** Run `python -I dev/bottest/v8bots.py lua B @dev/bottest/snip/t_gamemenu.lua`. Expected: FAIL.
- [ ] **Step 3:** Implement: post-hook `setupScrollList` on both menu types (idempotent: the Co-op index from the
  `selectMenuList` count each time); a hook on the deciding path from Task 1 that runs our line's `run` and skips
  the game's handling (void only); the game's cancel on a page calls `coop8_gamemenu_back`; the help line shows the
  selected line's hint (`scrollListSelectionChanged` post-hook).
- [ ] **Step 4:** Run the test. Expected: all PASS. Screenshot the main menu and a page (`winshot.py`).
- [ ] **Step 5: RF2/RF3.** In bot B (idle-gated): hover and click "Co-op" → page opens; click a page line → its
  `run` called; Backspace/Esc on a page → game list back, still in the main menu. Record in the test output.
- [ ] **Step 6:** Commit (`git commit -m "In-game co-op line: Co-op in the game's own menu list, with pages"`).

### Task 3: Pause-menu Co-op page and the F9 fallback

**Files:**
- Modify: `reframework/autorun/coop8_menu.lua`, `reframework/autorun/coop8_gamemenu.lua`
- Create: `dev/bottest/snip/t_pausemenu.lua`

**Interfaces:**
- Consumes: Task 2.
- Produces: `coop8_menu_page()` = the pause page: Go to my friend, Friend's body, Co-op messages, Supplies,
  Session (a sub-page: `coop8_lobby_session_lines("pause")` from Task 6, then Join a friend, Back; until Task 6 it
  holds Join a friend and Back), Leave co-op, Back. `coop8_menu_join_page()` = today's Join a friend page as a page.
  `coop8_gamemenu_pause_ok()` true when the pause menu got its Co-op line. The F9 drawn menu draws the same pages.

- [ ] **Step 1:** Write `t_pausemenu.lua` (bot B in play, pause menu open): PASS when the pause list has "Co-op";
  opening it shows the seven lines; deciding "Friend's body" flips `coop8_ghost_show`; the help line shows
  "<friend> - host/guest - <chapter>" or "No friend connected"; the F9 menu (opened by the test) lists the same
  labels.
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement: `coop8_menu.lua` builds its pages once and exposes them; F9 and L3+R3 stay only while
  `coop8_gamemenu_pause_ok()` is false. If Task 1 found fewer than 7 lines in the pause menu, the Session and Leave
  co-op lines move into the Session sub-page.
- [ ] **Step 4:** Run; expected PASS. Screenshot the pause page.
- [ ] **Step 5:** Commit (`git commit -m "Pause menu: Co-op page with the co-op settings"`).

### Task 4: Forced host role in `coop8_join.lua`

**Files:**
- Modify: `reframework/autorun/coop8_join.lua` (CRLF)
- Create: `dev/bottest/snip/t_forcerole.lua`

**Interfaces:**
- Produces: `coop8_join_force(role)` with `"host"`, `"joiner"` or `nil` (nil = the pick by time alone);
  `coop8_join_forced()` returns it. While set, the hello decision uses it; cleared by "Leave co-op", by the session
  ending (Task 6), and by `LEAVE_AFTER` without the friend. ALLOW gains `"^lobbystart "`.

- [ ] **Step 1:** Write `t_forcerole.lua` (bots A and B in play, linked): A `coop8_join_force("host")`, B
  `coop8_join_force("joiner")`, B sends `hello`; PASS when A's `coop8_join_role()` is `"host"` and B ends `"guest"`
  after "join over", although B played alone longer; `coop8_join_allows("lobbystart new 1 5")` is true for a joiner.
- [ ] **Step 2:** Run; expected FAIL (function nil).
- [ ] **Step 3:** Implement in the hello decision.
- [ ] **Step 4:** Run; expected PASS; `python -I dev/bottest/run_tests.py B t_join_allows` still PASS.
- [ ] **Step 5:** Commit (`git commit -m "Join: a forced role for sessions and lobby starts"`).

### Task 5: Steam lobby sessions in CoopNet.cs

**Files:**
- Modify: `reframework/plugins/source/CoopNet.cs`
- Create: `dev/cstest/cstest.csproj` (net10.0 console, compiles `../../reframework/plugins/source/CoopNet.cs`),
  `dev/cstest/Stubs.cs` (`REFrameworkNET.API.LogInfo/LogWarning/LogError`, the two plugin attributes),
  `dev/cstest/Program.cs` (the tests, a `FakeSteam : ILobbySteam`, a fake clock), `dev/bottest/snip/t_session_cmd.lua`

**Interfaces:**
- In CoopNet.cs: `internal interface ILobbySteam` (the calls below; `SteamLobby` implements it by P/Invoke) and
  `internal sealed class CoopSession(ILobbySteam steam, string version, Func<double> clock)` with
  `string Command(string args)` (after "session "; returns the text for `lastCommand`), `void Tick()`,
  `bool Active` (creating, hosting, joining, joined), `ulong LinkPeer` (0 = none), `string StateText()`,
  `string SessionsText()`, `string InvitesText()`, `void Leave(string why)`, `int Changes` counter (grows on every
  change of `StateText()`). Friends come from `ILobbySteam.Friends()` as
  `LobbyFriend(ulong Id, string Name, string Version, string Lobby, bool InvitesMe)` (`Lobby` = their
  `coop_re8_lobby` presence).
- Commands: `session host <public|friends|invite>` (leaves a current session first), `session leave`,
  `session find`, `session join <lobby id>`, `session invite <SteamID64>` (host: `InviteUserToLobby` and
  `coop_re8_to`), `session data <chapter|mode> <value...>` (host: lobby data and presence). `steam`, `steamadd`,
  `steamremove`, `steamleave` end a session first. Steam not ready: `state=failed error=Steam isn't running`.
- `coopnet_session.txt`, written at start (`state=none`) and on each change: `state=<none|creating|hosting|joining|
  joined|failed>`, `type=<public|friends|invite|->`, `lobby=<id|->`, `owner=<id|->`, `ownerName=<name|->`,
  `peer=<id|->`, `members=<n>`, `error=<text|->`. Lua may write a fake one for tests; CoopNet rewrites it only on
  its own changes.
- `coopnet_sessions.txt` after each find: first line `find=<searching|done|failed> <unix time> raw=<n>` (raw = lobbies
  Steam returned, our own included), then `<lobby>\t<friend|public>\t<host id>\t<members>/2\t<mode>\t<chapter>\t<host
  name>`, friends' first. Our own lobbies and other versions are never listed (RF8). Friends' sessions come from
  their `coop_re8_lobby` presence (same `coop_re8` version, type public or friends).
- `coopnet_invites.txt`, every 2 s: `<lobby>\t<friend id>\t<mode>\t<chapter>\t<friend name>` for friends of our
  version whose `coop_re8_to` holds our id and whose `coop_re8_lobby` is set.
- Behaviour: call results polled on the IO thread (`IsAPICallCompleted` / `GetAPICallResult`; LobbyCreated_t 513
  {int result; uint64 lobby} 16 bytes, LobbyMatchList_t 510 {uint count} 4 bytes, LobbyEnter_t 504 {uint64 lobby;
  uint perms; bool locked; uint resp} 24 bytes); no answer in 15 s → `failed` "no answer from Steam". Errors in
  words: create EResult ≠ 1 → "Steam said no (<n>)"; enter resp 2 "the session is gone", 3 "not allowed (invite
  only?)", 4 "the session is full", else "couldn't join (<n>)"; `join` with an id that isn't a lobby → "not a
  session". Host: member list read every second; `LinkPeer` = the other member. Guest: `LinkPeer` = the owner; when
  the owner changes to us or leaves the member list → `Leave("the host left")`, state `none`, `error=the host left`
  (RF7). `CoopNet.OnParty` returns at once while `Active`. `Version` = `"0.80"`.

- [ ] **Step 1: Write the failing C# tests** in `dev/cstest/Program.cs`, one function each, PASS/FAIL lines:
  `host_public` (creating → hosting, type, lobby id, all metadata, presence text, `LinkPeer` 0), `host_links_member`
  (member joins → `LinkPeer` = member; leaves → 0), `host_fails` (EResult 2 → failed "Steam said no (2)"),
  `host_times_out` (15 s → failed "no answer from Steam") (RF6), `join_links_owner`, `join_full` (resp 4),
  `join_not_a_lobby`, `guest_host_left` (RF7: state none, LeaveLobby called, `LinkPeer` 0), `leave_hosting`
  (LeaveLobby, presence cleared), `find_lists` (filters set; friends first; own lobby, invite-type friend sessions
  and other versions left out) (RF8), `invite` (InviteUserToLobby + `coop_re8_to`), `data_chapter` (lobby data and
  presence with a chapter holding spaces), `not_ready`.
- [ ] **Step 2:** Run `dotnet run --project dev/cstest`. Expected: build error (no `CoopSession`), i.e. RED.
- [ ] **Step 3:** Implement `ILobbySteam`, `SteamLobby`, `CoopSession`, the command routing, the link rule (Global
  Constraints), the three files; log every step as `[CoopNet] session: ...`.
- [ ] **Step 4:** Run `dotnet run --project dev/cstest`. Expected: every line PASS.
- [ ] **Step 5: In game.** Write `t_session_cmd.lua` (bot A; one Steam account): `session host invite` → within 15 s
  `state=hosting`, `type=invite`, a lobby id; `session data chapter <chapter>`; `session leave` → `state=none`;
  `session host public` + `session find` → `find=done` with `raw>=1` (Steam lists our own lobby), our lobby not in
  the list; `session join 1` → `state=failed` with "not a session"; `session leave`. Restart bot A
  (`python -I dev/bottest/start_nokeys.py A`, the plugin compiles at start), check the log for compile errors, run
  it. Expected: every line PASS.
- [ ] **Step 6:** Commit (`git commit -m "CoopNet: Steam lobby sessions (public, friends only, invite only)"`).

### Task 6: Sessions in the co-op pages

**Files:**
- Create: `reframework/autorun/coop8_lobby.lua`, `dev/bottest/snip/t_session_menu.lua`
- Modify: `reframework/autorun/coop8_menu.lua` (the Session sub-page, Join a friend session-aware),
  `dev/bottest/start_pair.py` (`prepare()` list)

**Interfaces:**
- Consumes: Task 5's commands and files; `coop8_join_force` (Task 4); Task 2 pages.
- Produces: `coop8_net_command(text)` (the queue); `coop8_session()` → `{ state, type, lobby, owner, owner_name,
  peer, members, error }`, re-read at most 2 times a second (`coop8_session_fake`, a table, stands in for the file
  in tests); `coop8_sessions_found()` → `{ state, raw, list = { { lobby, kind, host_id, members, mode, chapter,
  host_name } } }`; `coop8_invites()` → `{ { lobby, id, mode, chapter, name } }`; `coop8_lobby_session_lines(menu)`;
  `coop8_lobby_root_page()` (the main menu's page).
- Lines: not in a session: "Host a session" (page: Public / Friends only / Invite only / Back), "Find a session"
  (sends `session find`; page: "Searching..." until `find=done`, then "<host> - <chapter>" with value "friend" or
  "public", picking one sends `session join <lobby>`; "Search again"; Back), "Invites" with value the count (page:
  "<name> - <chapter>" → join; Back). Creating / joining: "Starting the session..." / "Joining <host>...", Cancel
  (`session leave`). In a session: a status line ("Session: <Public|Friends only|Invite only> - <n>/2"; the guest:
  "Session with <host>"), for the host "Invite a friend" (page of online friends with the mod's version →
  `session invite <id>`), "Leave session". `failed`: the not-in-session lines, the error in the first line's hint
  for 10 s. The main menu's root page: the session lines, the host's Start lines (Task 7), Join a friend, Back.
  "Join a friend" sends `session join <lobby>` for a friend hosting a public / friends session (or inviting us),
  else `steam <id>` as today.
- Roles: `hosting` → `coop8_join_force("host")`; `joined` → `"joiner"`; leaving those → `coop8_join_force(nil)`.
  The host sends `session data chapter` / `mode` when they change (checked every 2 s).

- [ ] **Step 1:** Write `t_session_menu.lua` (bot B main menu; sessions through `coop8_session_fake` and session
  files the test writes): the not-in-session lines show; "Host a session" > "Public" queues `session host public`
  and a second quick command waits for it (the queue); a `coopnet_sessions.txt` with one friend and one public
  session lists the friend first; `state=failed error=the session is full` shows "Couldn't join: the session is
  full" (RF6); `joined` then `none` clears the forced role (RF7); Join a friend picks `session join` for a hosting
  friend.
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run; expected PASS. Bot A for real: Host a session > Invite only → `state=hosting`, the status
  line; Leave session → `state=none`. Screenshots of the pages.
- [ ] **Step 5:** Commit (`git commit -m "Co-op pages: host, find and join sessions, invites"`).

### Task 7: Starting together: the host

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua`
- Create: `dev/bottest/snip/t_lobby_host.lua`

**Interfaces:**
- Consumes: Tasks 2, 4, 6 (`coop8_session().state == "hosting"`).
- Produces: in the main menu's root page, for the session's host, "Start: Continue", "Start: Load Game",
  "Start: New Game" (hints say the friend starts too). Sends `lobbystart <kind> <detail> <stamp>` on commit.

- [ ] **Step 1:** Write `t_lobby_host.lua` (bot B main menu, a real `session host invite`): the Start lines show;
  "Start: Load Game" opens the game's load screen (`GUIMainMenu.isOpenedLoadMenu` true) and nothing is sent;
  backing out sends nothing (RF4, the sent-event log); the same for the difficulty choice; `session leave` at the end.
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement: Continue → the game's `onContinue` path; Load → `onLoadGame`; New → `onNewGame`;
  commit detection by post-hooks on `onContinueDecide` / `onGoAheadContinue`, `SaveLoadHelper.StartLoad`,
  `onDecideDifficulty`.
- [ ] **Step 4:** Run; expected PASS. For real in bot B: Start: Continue → B loads in; `lobbystart continue -`
  in B's log.
- [ ] **Step 5:** Commit (`git commit -m "Lobby: the session host's Start lines"`).

### Task 8: Starting together: the guest

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua`
- Create: `dev/bottest/snip/t_lobby_guest.lua`

**Interfaces:**
- Consumes: `lobbystart` (Task 7), `coop8_join_force` (Task 4), the join's phase (`coop8_join_state.phase`).
- Produces: `coop8_lobby_state()` → `"idle"`, `"starting"`, `"asking"`; the ask-first page `{ title = "Co-op",
  lines = { "Start a new game", "Not now" } }` with the ask-first text in the help line.
- Reading in the menus: while there is no player, coop8_lobby reads `coopnet_rx.txt`'s `@V` block itself 5 times a
  second, acts only on `lobbystart` lines newer than `coop8_ev_ack`, than the last one it handled and than the
  newest line present when the session became `joined` (RF5), and never changes `coop8_ev_ack`. In play, its
  `coop8_event_handlers` entry skips a stamp it already handled and otherwise says "<host> started from the menu:
  you're already playing" once (RF5).

- [ ] **Step 1:** Write `t_lobby_guest.lua` (bots A and B at the main menu, B a guest through `coop8_session_fake`
  with A as owner): A sends `lobbystart continue - <stamp>`; PASS when B starts loading its own latest save within
  10 s, forced `"joiner"`; a second case with B in play gives the one message and B stays in play (RF5); a third
  with `lobbystart new 1 <stamp>` and B holding an autosave shows the ask-first page; a `lobbystart` written before
  B "joined" is ignored (RF5).
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement: continue / load → the game's Continue for B's own latest save (the join then reports
  same chapter / behind / ahead with the exact texts above); new → the ask-first page if an autosave exists, else a
  new game on the host's difficulty. Every start keeps the guest's own first / third person (read
  `UtilApp.isTPSGameMode()` before leaving the menu, pass it on to `requestLoadGameJump` / `requestNewGameJump`).
- [ ] **Step 4:** Run; expected PASS. Two-bot run: A Start: Continue; B ends "join over ... (now guest)".
- [ ] **Step 5:** Commit (`git commit -m "Lobby: the guest starts with the host"`).

### Task 9: Docs, a whole run, install and release v0.4

**Files:**
- Modify: `README.md` (title v0.4; Play section: Co-op in the menus, sessions), `SYNC_STATUS.md`,
  `reframework/autorun/coop8_menu.lua` (`local VERSION = "0.4"`); Create: `dev/release_notes_v0.4.md`

- [ ] **Step 1:** Restart both bots; A hosts (Invite only), B (fake guest session) starts with A; screenshots;
  `run_tests.py` whole list PASS; `dotnet run --project dev/cstest` PASS.
- [ ] **Step 2:** Update README and SYNC_STATUS (what was shown, what needs two Steam accounts); commit.
- [ ] **Step 3:** Final whole-branch review (fresh reviewer), one fix pass, merge to `main`.
- [ ] **Step 4:** Owner's game closed → back up its `reframework/autorun/coop8_*.lua`, `CoopNet.cs` and
  `coopnet_config.json` to `dev/backups/owner_game_<time>` → copy the shipped files in; compare by hash.
- [ ] **Step 5:** `python -I dev/build_zip.py`; push `main`; `gh release create v0.4` with both packages and the
  notes (owner asked for the release).
