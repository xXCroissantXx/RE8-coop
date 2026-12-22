# Co-op Lobby Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While in a session at the main menu, the Co-op page is a lobby: the session's details and actions on the left, everyone in the session standing in the menu's field as their character with name, view icon and Ready status over their heads, and a Ready step before the host starts.

**Architecture:** Each game publishes its own character / view / ready / difficulty as Steam lobby member data (CoopNet.cs CoopSession, `session me ...`), and every game reads all members' into coopnet_session.txt. coop8_lobby.lua turns that into the lobby page and the Ready rules (with a gate hook in coop8_gamemenu.lua for every start). A new coop8_stage.lua builds and places the bodies in the menu's scene and draws their tags; the menu's list is moved left and the logo hidden while the lobby shows.

**Tech Stack:** REFramework Lua (RE8), C# plugin (CoopNet.cs, .NET, dev/cstest), bot copies A/B (dev/bottest).

**Spec:** docs/superpowers/specs/2026-12-21-coop-lobby-design.md

## Global Constraints

- Sessions stay at 2 members (`_s.CreateLobby(t, 2)` unchanged); layout and data support up to 4 (`coop8_stage_fake_members` stands in for more).
- Member data keys exactly: `look` (a COOP8_LOOKS key), `view` (`fps` | `tps`), `ready` (`1` | `0`), `diff` (a difficulty name: `Casual` | `Standard` | `Hardcore`, or `-`), `ver` (the mod's VERSION string). Values pass through `CoopSession.Short(v, 24)`.
- Tag status text exactly: `Host`, `Ready`, `Not ready`. Lobby title exactly `Co-op lobby`. Host's wait lines: `Waiting for <names joined by ", ">` (a note) and `Start anyway`.
- A guest starts Not ready on joining, and again whenever a game starts and on every return to the main menu.
- Every start from the main menu while hosting (the lobby's and the game's own Continue / Load Game / New Game) goes through the Ready check; `lobbystart` gains a 4th field `anyway` (`1` | `0`); a 3-field `lobbystart` (older host) reads as anyway=1.
- Never change game-owned characters' motion banks; Single parameters get floats (`x + 0.0`); game arrays through `coop8_elements`; per-frame placement before LateUpdateBehavior with the load guard; every hook and callback tied to the script's GEN; pcall + log in on_pre_application_entry callbacks.
- Character files: asked for first (sdk.create_resource, held with add_ref), body built only once a probe object with the first mesh has joints (10 s at most, then that member stands as Ethan); never more than one character's files asked for per second.
- The game's list position, the logo's visibility and every created object are put back / destroyed on: leaving the session, a start, the main menu hidden (onHide), and a script reload.
- Line endings: coop8_lobby.lua, coop8_gamemenu.lua, coop8_marker.lua, CoopNet.cs, dev/cstest/Program.cs, run_tests.py, the installers, README.md: LF. New files: LF. Edit with Python `newline=""`, never `sed -i`.
- Test only on bot copies with the owner's game closed; saves unchanged after every bot run (`start_pair.py --down` says "saves unchanged"); one process on the bridge at a time.
- Commits only with the owner's yes (the executor stops at each commit step and asks); identity `-c user.name=xXCroissantXx -c user.email=58000484+xXCroissantXx@users.noreply.github.com`; message ends `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; staged diff scanned for `7656119`, `balme`, `@gmail` first (the cstest's `7656119800000000N` are made-up).

## Review Focus

1. **Two bots share one Steam account:** member data written by one bot is the same SteamID's as the other's, so a real two-bot session can't show two members' data. Expected: Lua tests use `coop8_session_fake` / `coop8_stage_fake_members`; the C# side is proven in cstest; the real two-person check is listed for the owner's playtest. (Task 1 `member_data_two_members`, Task 2 fakes.)
2. **A member whose character's files never load** (a newer mod's key, a DLC character the other game lacks): that member stands as Ethan with their tag, and nothing retries more than once a second. (Task 5 `t_stage_bodies` case "unknown look".)
3. **Leaving the lobby every way** (Leave session, the host leaving, a start, Back to the title screen, a reload while the lobby shows): no body, tag or icon left, the list back at its place, the logo shown. (Task 5 and Task 7 cleanup cases.)
4. **A guest who un-readies after the host's check** (during the difficulty screen): the guest's game ignores the start unless anyway=1. (Task 3 `t_lobby_ready_gate` case "un-ready at the jump".)
5. **Names with `<tags>`, tabs or 200 characters** from a stranger in a Public session: shortened and cleaned before they reach the tags. (Task 1 `member_data_cleaned`, Task 6 tag text case.)

---

### Task 1: Member data in CoopSession

**Files:**
- Modify: `reframework/plugins/source/CoopNet.cs` (ILobbySteam ~3288; CoopSession Command / ReadMembers / StateText ~3375-3641; Steam P/Invokes ~456-512; the real ILobbySteam adapter ~2684-2704)
- Test: `dev/cstest/Program.cs` (FakeSteam + new Run cases)

**Interfaces:**
- Produces (C#): `ILobbySteam.SetLobbyMemberData(ulong lobby, string key, string value)`, `ILobbySteam.GetLobbyMemberData(ulong lobby, ulong member, string key) -> string`; command `session me <key> <value>` (keys: look, view, ready, diff, ver; anything else → `"session: me look|view|ready|diff|ver <value>"`).
- Produces (file, coopnet_session.txt): a `self=<our SteamID64>` line, and after the existing lines one line per member in lobby order: `member<i>=<steamid>\t<name>\t<host 0|1>\t<look>\t<view>\t<ready>\t<diff>` (i from 1; `-` for a key not set; name and values through `Short(…, 32)` / `Short(…, 24)`).

- [ ] **Step 1: Write the failing tests** in dev/cstest/Program.cs. FakeSteam gets `MemberData[(lobby, member)][key]`, where Set writes under `SelfId`.
  - `member_data_set_on_enter`: `s.Command("me look chris_coat")` before hosting; after `Hosting(f, s, "public", L1)`, expect `f.GetLobbyMemberData(L1, f.SelfId, "look") == "chris_coat"`; `me ready 1` while hosting writes at once.
  - `member_data_two_members`: hosting, `f.Members[L1].Add(Stranger)`, `f.MemberData[(L1, Stranger)] = {look=rose, view=fps, ready=1}`; after `s_now += 1.1; s.Tick()`, `Kv(StateText())["member2"] == $"{Stranger}\tStranger\t0\trose\tfps\t1\t-"` and `member1` starts with `$"{f.SelfId}\tMe\t1\t"`; `self` reads `f.SelfId`.
  - `member_data_change_counted`: with two members, Changes after a tick; set the stranger's `ready` to 1; after the next member read (1.1 s) Changes has grown by 1; with nothing changed, the next read doesn't grow it.
  - `member_data_cleaned`: the stranger's name `"<b>Bad\tName</b>" + new string('x', 200)` and look `"a\tb"` come out with no `<`, `>` or tab, name at most 32 characters, look `"a b"`.
  - `me_unknown_key`: `s.Command("me colour red")` returns the usage text and sets nothing.
- [ ] **Step 2: Run them to see them fail.** Run: `dotnet run --project dev/cstest` Expected: compile error (no `GetLobbyMemberData` on ILobbySteam) — then, once the interface compiles, FAIL lines for the five names.
- [ ] **Step 3: Implement.** ILobbySteam's two methods; the real adapter through `SteamAPI_ISteamMatchmaking_SetLobbyMemberData(IntPtr, ulong, byte[], byte[])` / `SteamAPI_ISteamMatchmaking_GetLobbyMemberData(IntPtr, ulong, ulong, byte[]) -> IntPtr` (UTF-8, as SetLobbyData / GetLobbyData). CoopSession keeps `_me` (key → value), applies all of it on entering a lobby (created or joined) and on each `me` while in one; ReadMembers reads every member's five keys each MembersEvery and bumps `Changes` when any member's row changes (rows kept in a list compared as strings); StateText appends the member lines.
- [ ] **Step 4: Run.** Run: `dotnet run --project dev/cstest` Expected: every line PASS (the five new ones and all existing), exit code 0.
- [ ] **Step 5: Hot-reload check on bot B** (owner's game closed): copy CoopNet.cs into bot B's plugins/source, wait for "[CoopNet] started" in its log, host a session from the bot (`session host invite` through `v8bots.lua`'s coop8_net_command) and read coopnet_session.txt: a `member1=` line with the bot's id and `-` values, then after `session me look ethan` the look reads `ethan` within 2 s. Close with `start_pair.py --down` → "saves unchanged".
- [ ] **Step 6: Commit (ask the owner first).** `git add reframework/plugins/source/CoopNet.cs dev/cstest/Program.cs` — "CoopSession: each member's character, view, ready and difficulty as lobby member data".

### Task 2: The lobby's members and our own data in Lua

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua` (coop8_session ~86-96; the frame callback that sends `session data` ~195-205)
- Test: `dev/bottest/snip/t_lobby_members.lua`; register in `dev/bottest/run_tests.py` TESTS as `("t_lobby_members", None, 0, None)`

**Interfaces:**
- Consumes: Task 1's member lines and `session me`.
- Produces: `coop8_session().members_list` = array of `{ id = string, name = string, host = bool, look = string|nil, view = "fps"|"tps"|nil, ready = bool, diff = string|nil, me = bool }` in lobby order (`-` → nil); also honoured in `coop8_session_fake.members_list`. `coop8_lobby_members_parse(kv_table) -> members_list` (pure, for tests). `coop8_lobby_ready() -> bool`, `coop8_lobby_set_ready(bool)`, `coop8_lobby_not_ready() -> { names }` (guests whose `ready` isn't true; empty when not hosting). `coop8_lobby_me_lines(state) -> { "session me <key> <value>", ... }` (pure: the lines to send for a `{ look, view, ready, diff, ver }` table against the last sent one).

- [ ] **Step 1: Write the failing test** t_lobby_members.lua: `coop8_lobby_members_parse({ member1 = "111\tMe\t1\tethan\ttps\t1\tStandard", member2 = "222\tFriend\t0\t-\tfps\t0\t-", self = "111" })` gives 2 rows with `rows[1].host == true, rows[1].me == true, rows[2].look == nil, rows[2].view == "fps", rows[2].ready == false`; `member3` absent → 2 rows; a row with fewer than 7 fields is skipped. `coop8_lobby_me_lines({ look = "rose", view = "tps", ready = false, diff = "-", ver = "0.5.19" }, nil)` returns 5 lines; with the same table as last → 0 lines; with only `ready` changed → `{ "session me ready 1" }`. With `coop8_session_fake = { state = "hosting", members_list = { host row, { name = "Friend", ready = false } } }`: `coop8_lobby_not_ready()` → `{ "Friend" }`; as `state = "joined"` → `{}`. Prints `TLM PASS n` or `FAIL ...`.
- [ ] **Step 2: Run on bot B at the main menu** (`python -I title_only.py B`, then `python -I run_tests.py B t_lobby_members`). Expected: FAIL `coop8_lobby_members_parse missing`.
- [ ] **Step 3: Implement** in coop8_lobby.lua: the parse (our own row by Task 1's `self=` line), `members_list` in coop8_session(), `ready` kept in `L.ready` (false on joining, on `onHide` of the main menu, on any lobbystart sent or followed, and when the main menu appears), the me-lines sent from the existing session frame callback (look = `coop8_my_look`, view from `tps_choice()`, diff = `DIFF_NAMES[getDifficulty(false)]` or `-`, ver = the menu's VERSION via `coop8_menu_version()` if present else `-`).
- [ ] **Step 4: Run.** Same command. Expected: `TLM PASS` and t_lobby_host / t_session_menu still PASS (`python -I menu_suite.py B` → no new FAIL).
- [ ] **Step 5: Commit (ask the owner first).**

### Task 3: The Ready gate on every start

**Files:**
- Modify: `reframework/autorun/coop8_gamemenu.lua` (the HANDLERS pre-hook ~517-538), `reframework/autorun/coop8_lobby.lua` (send_start ~601-610; lobbystart parse ~952 and ~966; on_lobbystart ~775)
- Test: `dev/bottest/snip/t_lobby_ready_gate.lua`; TESTS `("t_lobby_ready_gate", None, 0, None)`

**Interfaces:**
- Consumes: `coop8_lobby_not_ready()`, `coop8_lobby_ready()` (Task 2).
- Produces: `coop8_gamemenu_start_gate` — a global the lobby sets to `fn(method) -> page|nil`; coop8_gamemenu.lua calls it in the HANDLERS pre-hook for `onContinue`, `onLoadGame`, `onNewGame` when no page shows and the row isn't the Co-op line, and if it returns a page, skips the original and opens that page (as the Co-op line does, through S.pending). `coop8_lobby_wait_page(method) -> page|nil` (nil when not hosting or nobody is not ready; else lines: a note `Waiting for <names>`, `Start anyway` → sets `L.anyway = true` and calls `coop8_gamemenu_call("main", method)`, `Back`). `coop8_lobby_start_allowed(ready, anyway) -> bool` (= `ready or anyway`). `coop8_lobby_parse_start(text) -> kind, field, stamp, anyway` (anyway true for a 3-field text).

- [ ] **Step 1: Write the failing test.** With a fake hosting session whose friend isn't ready: `coop8_lobby_wait_page("onNewGame")` has a first line label `Waiting for Friend` and a line `Start anyway`; with the friend ready → nil; as a guest → nil. `coop8_lobby_parse_start("lobbystart new d1948795948vt 1734800000001 0")` → `"new", "d1948795948vt", "1734800000001", false`; the 3-field form → anyway true. `coop8_lobby_start_allowed(false, false) == false`, `(false, true) == true`, `(true, false) == true`. Un-ready at the jump: fake guest, `coop8_lobby_set_ready(true)` then `(false)`, and the guest's follow decision for a start with anyway=0 says "not ready" (expose `coop8_lobby_follow_decision(kind, anyway) -> "follow" | "not ready"`). `TRG PASS n`.
- [ ] **Step 2: Run on bot B** (`python -I run_tests.py B t_lobby_ready_gate`). Expected: FAIL `coop8_lobby_wait_page missing`.
- [ ] **Step 3: Implement.** The gate global and its call in coop8_gamemenu.lua's pre-hook (S.bypass, set by coop8_gamemenu_call, still lets "Start anyway" and the lobby's own starts through, so the lobby clears `L.anyway` only after the start is sent); send_start adds ` 1` / ` 0` from `L.anyway`; both lobbystart parses use coop8_lobby_parse_start; on_lobbystart from the main menu follows only when `coop8_lobby_follow_decision` says so, else logs and says "<host> started without you: you weren't ready". A guest in play is unchanged (the auto New Game pull of 2026-12-20 still happens only when anyway=1 or the guest is ready — a guest in play is never ready, so the host's tag view shows them Not ready and the host chooses).
- [ ] **Step 4: Run.** Same, then `python -I menu_suite.py B`. Expected: `TRG PASS`, no new FAIL in the suite; `python -I t_auto_new.py` (two bots, its existing check) still passes with the host choosing Start anyway (update its script to choose it, noting why in its header).
- [ ] **Step 5: Commit (ask the owner first).**

### Task 4: The lobby page

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua` (coop8_lobby_session_lines ~430-500, coop8_lobby_start_lines ~550, coop8_lobby_root_page ~501)
- Test: `dev/bottest/snip/t_lobby_page.lua`; TESTS `("t_lobby_page", None, 0, None)`; update `snip/t_session_menu.lua` / `t_review_lobby.lua` expectations that name `Start: Continue` (the starts now sit one page down)

**Interfaces:**
- Consumes: Task 2 and Task 3 functions; `coop8_look_pages(open, back)` (coop8_menu.lua).
- Produces: at the main menu in a hosting/joined session, the root page's `title = "Co-op lobby"` and lines — host: `Start the game...` (opens the wait page if anyone isn't ready, else the starts page with the existing `Start: Continue` / `Start: Load Game` / `Start: New Game` lines), `Your character` (value = the look's name), `Invite a friend`, `Leave session`; guest: `Ready` (value `Ready` / `Not ready`, toggles), `Your character`, `Leave session`. `coop8_lobby_info() -> { title, lines = { "<type> - <chapter> - <diff>", "Players n/m" } }` for Task 7's header. Auto-open: on the frame the main menu is shown (drawn) with the session hosting/joined and the game's list showing, `coop8_gamemenu_open("main", coop8_lobby_root_page())` once per arrival.

- [ ] **Step 1: Write the failing test** with fakes: host session → labels exactly `{ "Start the game...", "Your character", "Invite a friend", "Leave session" }` (notes excluded); guest → `{ "Ready", "Your character", "Leave session" }`, running `Ready` flips `coop8_lobby_ready()` and the value; `coop8_lobby_info().lines[2] == "Players 2/2"`; no session → the old root lines (`Quick join` first). `TLP PASS n`.
- [ ] **Step 2: Run on bot B.** Expected: FAIL on the host labels.
- [ ] **Step 3: Implement** (the rows still fit `MAX_LINES` 7 with the "Catch up" / "Load the host's world" lines in F9; the main menu's lobby has no notes but the failure note).
- [ ] **Step 4: Run** t_lobby_page and `menu_suite.py B`. Expected: `TLP PASS`, suite PASS with the updated expectations; plus the real-keys check t_coop_reopen (TCR1-8) still passes (it presses through the Co-op page; adjust only its expected labels).
- [ ] **Step 5: Commit (ask the owner first).**

### Task 5: The bodies in the field (coop8_stage.lua)

**Files:**
- Create: `reframework/autorun/coop8_stage.lua`
- Modify: `install-village-coop.ps1` ($OurFiles), `install-linux.sh` (OUR_FILES), `dev/build_zip.py` only if it lists scripts itself
- Test: `dev/bottest/snip/t_stage_bodies.lua`; TESTS `("t_stage_bodies", "TSB", 20, None)`

**Interfaces:**
- Consumes: `coop8_session().members_list` (Task 2) or `coop8_stage_fake_members` (same row shape, wins when a table), `COOP8_LOOKS` / `coop8_look_by_key` (coop8_ghost.lua), `coop8_gamemenu_state("main")`.
- Produces: `coop8_stage_bodies() -> { { id, look, ready_files = bool, built = bool, root = GameObject|nil, endf = number, pos = Vector3f } }` in slot order; `coop8_stage_clear()` (destroys every stage object); `coop8_stage_slot_pos(i, n) -> Vector3f, yaw` (pure placement for n bodies from the measured spot); objects named `coop8_stage_<i>` / `coop8_stage_<i>_<part>` in the MainMenu folder.

- [ ] **Step 1: Write the failing test** (bot B at the main menu, no session): set `coop8_stage_fake_members` to 2 rows (ethan, heisenberg); within 20 s `#coop8_stage_bodies() == 2`, each `built`, `endf > 0`, its layer frame moving over 0.5 s, joints > 0, drawn; the two positions ≥ 0.8 m apart; both project on screen (draw.world_to_screen) right of 35 % of the width. Then 4 rows (+ rose, chris_tac): 4 bodies, each on screen. Then one row's look `"unknown_key"`: that body builds as Ethan. Then change a row's look: rebuilt as the new look within 15 s. Then `coop8_stage_fake_members = {}`: 0 bodies and no GameObject named `coop8_stage*` in the scene. Reload `coop8_stage.lua` with 2 rows up (`reload.py B coop8_stage`): still exactly 2 bodies (no leftover). `TSB PASS n`.
- [ ] **Step 2: Run on bot B** (`python -I title_only.py B` then `python -I run_tests.py B t_stage_bodies`). Expected: FAIL `coop8_stage_bodies missing`.
- [ ] **Step 3: Implement.** The build follows coop8_ghost.lua build_ghost for a character (parts, materials, ComputeSkinning, SameJointsConstraint, scale, lift, Motion + TreeLayer + DynamicMotionBank, the character's bank or Ethan's TPS bank + joint map, chain, facial idle, hair colour), without weapons, events or streaming; stand clip 10 (changeMotion 6 params, floats), asked again until EndFrame > 0 (memory: assert the clip plays). Placement from the spike's spot (≈ 52.6, -36.4, 111.2, camera at 55.66, -34.82, 112.96): slots spread across the right two thirds of the view, about 2.6 m from the camera, facing it, ground height measured per slot on the bots (record the values in the file's header). Shown only while: at the main menu, session hosting/joined (or the fake), not loading. Cleared on leaving, start, onHide, reload (GEN).
- [ ] **Step 4: Run.** Same. Expected: `TSB PASS`. Then screenshots (`winshot.py B`) with 1, 2 and 4 fake bodies in each of the menu's times of day (MainMenu_Morning / Day / Evening / Night: switch by the folder's Active on the bot, dev only) for the owner; `start_pair.py --down` → "saves unchanged".
- [ ] **Step 5: Commit (ask the owner first).**

### Task 6: Tags and view icons

**Files:**
- Create: `dev/make_view_icons.py` (draws `reframework/data/coop8/view_fps.png` and `view_tps.png`, 64×64 RGBA, standard library only); the two PNGs
- Modify: `reframework/autorun/coop8_stage.lua`; installers (the PNGs); `dev/build_zip.py` if it lists data files
- Test: `dev/bottest/snip/t_stage_tags.lua`; TESTS `("t_stage_tags", "TST", 20, None)`

**Interfaces:**
- Consumes: Task 5's bodies and members.
- Produces: `coop8_stage_tags() -> { { id, name, status = "Host"|"Ready"|"Not ready", view = "fps"|"tps"|nil, x, y, icon_shown = bool } }` (screen place of the tag's centre); `coop8_stage_tag_text(row) -> name, status` (pure: name through the same cleaning as Task 1, at most 32 characters).

- [ ] **Step 1: Owner checkpoint.** Run `python -I dev/make_view_icons.py`, send both PNGs (scaled ×4 preview) to the owner and wait for their yes or changes before Step 2. (Spec: "shown to the owner before they go in".)
- [ ] **Step 2: Write the failing test** with 2 fake rows (host ethan tps ready, guest rose fps not ready): `coop8_stage_tags()` has 2 entries; statuses `Host`, `Not ready`; each tag's y above its body's head's screen y and x within 60 px of it; `icon_shown` true for both; a row with name `"<b>x</b>\tY"` gives a name with no `<`, `>`, tab. `TST PASS n`.
- [ ] **Step 3: Run on bot B.** Expected: FAIL `coop8_stage_tags missing`.
- [ ] **Step 4: Implement.** Name and status drawn as coop8_marker.lua draws names (draw.text with its loaded font, the soft shadow), unless a via.gui.Text given the menu row's font proves to work in a quick bot check (the spec leaves this to the builder; record which in the file header). The icon: a via.gui.Texture with the PNG (io.open "rb", createPngTexture, setPngTexture), a unique name per tag, added under the main menu's GUI, placed each frame at the projected point (map screen pixels to the GUI's coordinates; measure on the bot). Removed with the bodies.
- [ ] **Step 5: Run.** Same. Expected: `TST PASS`; screenshot for the owner with 2 fake rows.
- [ ] **Step 6: Commit (ask the owner first).**

### Task 7: The menu's look (list left, logo hidden, header)

**Files:**
- Modify: `reframework/autorun/coop8_gamemenu.lua` (or coop8_stage.lua if it owns the GUI changes; one owner only)
- Test: `dev/bottest/snip/t_lobby_look.lua`; TESTS `("t_lobby_look", None, 0, None)`

**Interfaces:**
- Consumes: `coop8_lobby_info()` (Task 4), the lobby showing = the root page is the lobby page.
- Produces: `coop8_gamemenu_lobby_look(on: bool)`; `coop8_gamemenu_look_state() -> { list_x, list_x_game, logo_visible, header_shown }`.

- [ ] **Step 1: Find the elements on bot B** (a probe, not committed): the list's panel (`sl_list`'s parent chain) position, the logo's element name; record both in the file header.
- [ ] **Step 2: Write the failing test:** lobby look on → `list_x < list_x_game` (moved left), `logo_visible == false`, `header_shown == true`; off → `list_x == list_x_game`, logo visible, header gone; on then `onHide` (call the menu's hide path) → off state; on then reload coop8_gamemenu → off state after the reload's repair. `TLL PASS n`.
- [ ] **Step 3: Run on bot B.** Expected: FAIL `coop8_gamemenu_lobby_look missing`.
- [ ] **Step 4: Implement.** The header (`Co-op lobby`, then coop8_lobby_info's lines) drawn the same way Task 6 draws tags, top left, in the list's column.
- [ ] **Step 5: Run** t_lobby_look, `menu_suite.py B` (mouse and keys checks still pass with the list moved: the click zones follow the rows). Expected: all PASS. Screenshot for the owner: the full lobby with 2 fake members.
- [ ] **Step 6: Commit (ask the owner first).**

### Task 8: Docs, installers and the whole check

**Files:**
- Modify: `README.md` (the Co-op page section: the lobby, Ready, characters in the field), `SYNC_STATUS.md` (a "Lobby" section with the facts measured), `dev/bottest/run_tests.py` (all new tests registered), installers (checked: coop8_stage.lua and the two PNGs in both lists)

- [ ] **Step 1:** `python -I dev/build_zip.py` then `python -I dev/test_installers.py win`, `lin`, `pkg`. Expected: all pass, the zip holds coop8_stage.lua and `reframework/data/coop8/view_*.png`.
- [ ] **Step 2:** Full suites on fresh bots (`bash results/fresh.sh`, then `run_tests.py B` and `run_tests.py A`). Expected: no FAIL beyond the known setup ones listed in the ledger; saves unchanged.
- [ ] **Step 3:** The playtest list for the owner (what bots can't prove: two real Steam accounts' member data, a friend's tag and body appearing on join, Ready across two PCs).
- [ ] **Step 4: Commit (ask the owner first).**
