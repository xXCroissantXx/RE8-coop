# Co-op in the game's own menus: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a native "Co-op" line in Resident Evil Village's main menu and pause menu that opens the co-op pages in the
game's own list, with a lobby whose Start (Continue / Load Game / New Game / Chapter) starts both players' games.

**Architecture:** a new `coop8_gamemenu.lua` drives the game's own `via.gui.ScrollList` in `app.GUIMainMenu` and
`app.GUIPauseMenu`: it adds the Co-op line in the hidden spare slot and swaps the list's texts for "pages" (tables of
lines). A new `coop8_lobby.lua` holds the start-together logic (host commit detection, the `lobbystart` event, the
guest's start with an ask-first page). `coop8_join.lua` gets a forced-role switch; `coop8_menu.lua` exposes its
settings lines so the pause page reuses them and keeps F9 only as the fallback.

**Tech Stack:** REFramework Lua (sdk hooks, `re.on_frame`), the existing CoopNet event channel
(`coop8_send_event(text)`, `coop8_event_handlers`), dev bot copies A/B driven by `dev/bottest/v8bots.py`.

**Spec:** `docs/superpowers/specs/2026-11-29-coop-in-game-menus-design.md`

## Global Constraints

- Every hook body is `pcall`-wrapped; on any error the hook does nothing and the game's menu behaves unmodified.
- Never SKIP a hooked method that returns an object; skipping is allowed only on void methods (project rule).
- Scripts use a generation guard: `local GEN = (coop8_<name>_gen or 0) + 1; coop8_<name>_gen = GEN`, and every
  callback returns at once when `coop8_<name>_gen ~= GEN`.
- No art or files copied from the game; only the game's own interface objects, driven at runtime.
- No dev tools in the shipped `reframework/`; test snippets live in `dev/bottest/snip/`.
- Saves stay blocked in the bot copies (dev save guard); never test in the owner's game.
- Keys go only to bot windows and only after the owner has been idle 60 s (`start_pair.idle_seconds()`).
- Exact copy: line "Co-op"; ask-first text: "Your save is further along than <host>'s. Start a new game to play
  together? Your autosave will be replaced."; Chapter line label "Start: Chapter (test)"; Chapter timeout 120 s.
- Event: `lobbystart <kind> <detail>`, kind one of `continue`, `load`, `new`, `chapter`; sent only after the host
  committed (slot picked / difficulty picked / chapter picked), never when the line is pressed.

## Review Focus

1. The game re-runs `setupScrollList` (language change, re-show after a sub-menu): the Co-op line must still be
   there exactly once, never doubled.
2. Mouse hover and click on the Co-op line and on page lines behave like the game's lines (hover moves the
   cursor, click decides), including after a page swap changes `ItemCount`.
3. Pressing the game's cancel/back on a co-op page returns to the game's own list, not out of the main menu.
4. The host backs out of the game's load screen or difficulty choice: no `lobbystart` is sent.
5. `lobbystart` arrives while the guest is already in play (not in the main menu): it is ignored with a message,
   the guest's game is never pulled out.

Each line has a test in the task that owns the code (marked "RF1".."RF5").

---

### Task 1: Measure the menus in game (facts the other tasks depend on)

**Files:**
- Create: `dev/bottest/snip/menu_facts.lua`
- Modify: `SYNC_STATUS.md` (new section "## Game menus (2026-11-29)")

**Interfaces:**
- Produces, recorded in SYNC_STATUS.md for later tasks: the pause menu's GUI item count vs `ItemCount` (spare slot
  yes/no and its name); the child path from a `via.gui.SelectItem` to its `via.gui.Text`; whether
  `Text.set_Message(string)` shows on screen and survives a frame; which method runs when a line is decided by
  keyboard, pad and mouse (candidates: `updateInput`, `mouseHitController`, `ScrollList` events, `on<Item>`);
  whether `ScrollList.set_ItemCount(n)` with n > GUI items scrolls; the description (help line) Text element.

- [ ] **Step 1:** Write `menu_facts.lua`: read-only; for the found `app.GUIMainMenu` or `app.GUIPauseMenu`, print
  `ItemCount`, `ItemMax`, every `SelectItem` (name, visible, its Text child path and message), the help-line Text
  path, and install temporary pre-hooks (logging only, never skipping) on `updateInput`, `scrollListSelectionChanged`
  and each `on<Item>` method that write the method name and `SelectedIndex` to `coop8_menu_facts.txt`.
- [ ] **Step 2:** Run in bot B at the main menu (`python -I dev/bottest/title_only.py B`, then
  `python -I dev/bottest/v8bots.py lua B @dev/bottest/snip/menu_facts.lua`). Expected: 7 SelectItems, `item6`
  hidden.
- [ ] **Step 3:** Set `item6`'s text to "Co-op" and make it visible by hand in a snippet, raise `ItemCount` to 7,
  take `python -I dev/bottest/winshot.py B shot.png 1.0`. Expected: a 7th line "Co-op" in the game's font.
- [ ] **Step 4:** Decide lines by keyboard (Enter), and by mouse click, in bot B only (idle-gated, as
  `close_pause.py` sends keys); read `coop8_menu_facts.txt`. Expected: the deciding method and index logged.
- [ ] **Step 5:** Load bot B into the game, open the pause menu (`app.GUIPauseMenu`), run the facts snippet again.
- [ ] **Step 6:** Write the facts into SYNC_STATUS.md; commit `menu_facts.lua` and SYNC_STATUS.md
  (`git commit -m "Game menus: measured facts for the in-game co-op line"`).

### Task 2: `coop8_gamemenu.lua`: the Co-op line and pages in the game's list

**Files:**
- Create: `reframework/autorun/coop8_gamemenu.lua`
- Create: `dev/bottest/snip/t_gamemenu.lua`
- Modify: `dev/bottest/start_pair.py` (`prepare()` file list: add the new script)

**Interfaces:**
- Consumes: Task 1's facts (spare slot, Text path, deciding method).
- Produces:
  - `coop8_gamemenu_register(menu, root_page_fn)`: `menu` is `"main"` or `"pause"`; `root_page_fn()` returns the
    page that the Co-op line opens.
  - A page is `{ title = string, lines = { { label = string|fn, hint = string|fn, run = fn(now) } ... } }`;
    `label`/`hint` may be functions returning a string (read each time the page is shown or refreshed).
  - `coop8_gamemenu_open(menu, page)` pushes a page; `coop8_gamemenu_back(menu)` pops; popping the last page
    restores the game's own list.
  - `coop8_gamemenu_refresh(menu)` re-reads labels and hints of the shown page.
  - `coop8_gamemenu_state(menu)` returns `"game"` (game's own list) or `"page"`.

- [ ] **Step 1: Write the failing test** `t_gamemenu.lua` (bot B at the main menu), printing PASS/FAIL lines:
  - after load: the list shows the game's 6 lines plus one line whose text is "Co-op", exactly once;
  - after calling the main menu's `setupScrollList` again twice: still exactly one "Co-op" (RF1);
  - `coop8_gamemenu_open("main", {title="T", lines={{label="A"},{label="B"}}})`: `ItemCount` 2, texts "A","B";
  - `coop8_gamemenu_back("main")`: 6 game lines + "Co-op" again, `coop8_gamemenu_state("main") == "game"`.
- [ ] **Step 2:** Run it: `python -I dev/bottest/v8bots.py lua B @dev/bottest/snip/t_gamemenu.lua`. Expected: FAIL
  (`coop8_gamemenu_open` is nil).
- [ ] **Step 3:** Implement `coop8_gamemenu.lua`: post-hook `setupScrollList` on both menu types (idempotent: the
  Co-op line's index is recomputed from `selectMenuList` count each time); a hook on the deciding method found in
  Task 1 that, when the decided index is ours or a page is shown, runs our line's `run` and skips the game's
  handling (void method only); the game's cancel input on a page calls `coop8_gamemenu_back`; the help line shows
  the selected line's hint (`scrollListSelectionChanged` post-hook).
- [ ] **Step 4:** Run the test again. Expected: all PASS. Screenshot the main menu and a page with `winshot.py`.
- [ ] **Step 5: RF2/RF3.** In bot B (idle-gated keys/mouse): hover and click "Co-op" → page opens; click a page line
  → its `run` called (test page line sets a global); Backspace/Esc on a page → game list back, still in the main
  menu. Record the outcome lines in the test output.
- [ ] **Step 6:** Add the script to `start_pair.prepare()`; commit
  (`git commit -m "In-game co-op line: Co-op in the game's own menu list, with pages"`).

### Task 3: Pause-menu Co-op page and the F9 fallback

**Files:**
- Modify: `reframework/autorun/coop8_menu.lua` (export lines; F9 only when the pause menu has no spare slot)
- Modify: `reframework/autorun/coop8_gamemenu.lua` (register `"pause"`)
- Create: `dev/bottest/snip/t_pausemenu.lua`

**Interfaces:**
- Consumes: `coop8_gamemenu_register`, `coop8_gamemenu_open` (Task 2).
- Produces: `coop8_menu_lines()` returns today's F9 lines as page lines (same labels, hints, actions:
  Go to my friend, Friend's body, Co-op messages, Supplies, Join a friend, Leave co-op), plus `coop8_menu_join_page()`
  returning the "Join a friend" page; `coop8_gamemenu_pause_ok()` returns true when the pause menu got its Co-op line.

- [ ] **Step 1:** Write `t_pausemenu.lua` (bot B in play, pause menu open): PASS when the pause list has a "Co-op"
  line; opening it shows the six lines plus "Back"; deciding "Friend's body" flips `coop8_ghost_show`; the help line
  shows "<friend> - host/guest - <chapter>" (or "No friend connected").
- [ ] **Step 2:** Run it; expected FAIL.
- [ ] **Step 3:** Implement: `coop8_menu.lua` builds its lines once and exposes them; the drawn F9 menu and L3+R3
  stay active only while `coop8_gamemenu_pause_ok()` is false (Task 1 decides which case ships).
- [ ] **Step 4:** Run the test; expected PASS. Screenshot the pause page.
- [ ] **Step 5:** Commit (`git commit -m "Pause menu: Co-op page with the co-op settings"`).

### Task 4: Forced host role in `coop8_join.lua`

**Files:**
- Modify: `reframework/autorun/coop8_join.lua`
- Create: `dev/bottest/snip/t_forcerole.lua`

**Interfaces:**
- Produces: `coop8_join_force(role)` with `role` `"host"`, `"joiner"` or `nil` (nil = back to today's pick by time
  alone). While set, the hello decision uses it instead of the alone-time comparison; it is cleared by
  "Leave co-op", by returning to the main menu, and by `LEAVE_AFTER` without the friend.

- [ ] **Step 1:** Write `t_forcerole.lua` (bots A and B in play, linked): A runs `coop8_join_force("host")`, B
  `coop8_join_force("joiner")`, B sends `hello` (restart the link handshake the way `rejoin` does); PASS when
  `coop8_join_role()` is `"host"` in A and B ends `"guest"` after "join over", even though B played alone longer.
- [ ] **Step 2:** Run; expected FAIL (function nil).
- [ ] **Step 3:** Implement `coop8_join_force` in the hello decision.
- [ ] **Step 4:** Run; expected PASS. Rerun `python -I dev/bottest/catchup_test.py c02_1_Main 1800 --freeze 45`:
  same outcome as the 2026-11-29 baseline (join over, only the BarnMain/CultHouse "B ahead" lines).
- [ ] **Step 5:** Commit (`git commit -m "Join: a forced role for lobby starts"`).

### Task 5: `coop8_lobby.lua`: the lobby page and the host's start

**Files:**
- Create: `reframework/autorun/coop8_lobby.lua`
- Create: `dev/bottest/snip/t_lobby_host.lua`
- Modify: `dev/bottest/start_pair.py` (`prepare()` list)

**Interfaces:**
- Consumes: Task 2 pages, Task 3 `coop8_menu_join_page()`, Task 4 `coop8_join_force`.
- Produces: the main menu's root page (registered with `coop8_gamemenu_register("main", ...)`) with lines
  "Start: Continue", "Start: Load Game", "Start: New Game", "Start: Chapter (test)", "Join a friend", "Leave co-op",
  "Back"; help line "<friend> - online/in the lobby/playing" or "No friend connected". Sends
  `lobbystart <kind> <detail>` on commit (detail: slot number for `load`, difficulty for `new`, chapter name for
  `chapter`, `-` for `continue`), and `lobbyhere` every 5 s while the lobby page is shown.

- [ ] **Step 1:** Write `t_lobby_host.lua` (bot B main menu): open the lobby page; PASS when the seven lines show;
  "Start: Load Game" opens the game's load screen (`GUIMainMenu.isOpenedLoadMenu` true) and nothing is sent; backing
  out of the load screen sends nothing (RF4, read the sent-event log); the same for the difficulty choice.
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement: Continue calls the game's `onContinue` path; Load opens `onLoadGame`; New opens
  `onNewGame`; commit detection by post-hooks on the game's own decide methods (`onContinueDecide` /
  `onGoAheadContinue`, the load screen's slot load `SaveLoadHelper.StartLoad`, `onDecideDifficulty`) that send
  `lobbystart` and call `coop8_join_force("host")`.
- [ ] **Step 4:** Run; expected PASS. Then for real in bot B: Start: Continue → B loads in;
  `lobbystart continue -` in B's log.
- [ ] **Step 5:** Commit (`git commit -m "Lobby: start lines in the main menu's co-op page"`).

### Task 6: The guest's start, with ask-first

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua`
- Create: `dev/bottest/snip/t_lobby_guest.lua`

**Interfaces:**
- Consumes: `lobbystart` (Task 5), `coop8_join_force` (Task 4), the join's "ahead" report (`joinahead` /
  coop8_join.lua's ahead message).
- Produces: guest behaviour per kind (spec section 3); the ask-first page `{title="Co-op", lines={"Start a new
  game", "Not now"}}` with the exact ask-first text in the help line; `coop8_lobby_state()` returning
  `"idle"`, `"starting"`, `"asking"`, `"joined"`.

- [ ] **Step 1:** Write `t_lobby_guest.lua` (bots A and B at the main menu, B in the lobby page): A's test sends
  `lobbystart continue -`; PASS when B starts loading its own latest save within 10 s and B's role is forced
  `"joiner"`; a second case with B in play (not in the main menu) logs "ignored: already playing" and B stays
  in play (RF5).
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement: on `lobbystart` in the main menu: continue/load → the game's Continue for B's own
  latest save; if the join then reports ahead → `requestMainMenuJump`, then the ask-first page; new → ask-first page
  if `SaveLoadHelper.HasAutoSave()`, else new game on the host's difficulty; chapter → as new, then the join moves
  it forward. "Not now" leaves the session (`coop8_join_force(nil)`, "steamleave" is NOT sent; just no join).
  Every start keeps the guest's own first/third person choice: read `UtilApp.isTPSGameMode()` /
  `SceneTransitionManager.get_isBootTPSModeFlg()` before leaving the menu and pass it to `requestLoadGameJump` /
  `requestNewGameJump` (test: B in first person stays first person after a lobby start).
- [ ] **Step 4:** Run; expected PASS. Full two-bot run: A Start: Continue; B ends "join over ... (now guest)".
- [ ] **Step 5:** Commit (`git commit -m "Lobby: the guest starts with the host, asking before a new game"`).

### Task 7: Start: Chapter (test)

**Files:**
- Modify: `reframework/autorun/coop8_lobby.lua`
- Create: `dev/bottest/snip/t_lobby_chapter.lua`

**Interfaces:**
- Consumes: Task 5's page; `ChapterFolderController.requestChangeChapter_InGame` and the ChapterNameHash
  (MurmurHash3-x86-32, seed 0xFFFFFFFF, UTF-16 name), as in `dev/bottest/chapter_jump.py`.
- Produces: a chapter page listing the main chapters (Chapter1, Chapter2_1 ... from `coop8_chapter_rank`), and
  the jump after the new game's first in-play moment; timeout 120 s → `requestMainMenuJump(false)` with the
  message "Couldn't reach <chapter>: back to the main menu".

- [ ] **Step 1:** Write `t_lobby_chapter.lua`: chapter page lists ≥ 10 chapters; choosing "Chapter2_1" in bot B
  leads to `coop8_current_chapter() == "Chapter2_1"` within 120 s, else the main menu with the message.
- [ ] **Step 2:** Run; expected FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run; record the outcome (PASS, or the timeout path taken) in SYNC_STATUS.md.
- [ ] **Step 5:** Commit (`git commit -m "Lobby: start at a chapter (test)"`).

### Task 8: Docs and a whole run

**Files:**
- Modify: `README.md` (Play section: Co-op in the main menu and pause menu; F9 only if still used),
  `SYNC_STATUS.md` (rows: in-game Co-op line, lobby start kinds, tested how)

- [ ] **Step 1:** Restart both bots (`python -I dev/bottest/start_pair.py`), run A: Start: New Game with B in the
  lobby page; screenshots of both; B asked first (B has an autosave), answer "Start a new game" by the page line;
  both end in Chapter1 with B "now guest".
- [ ] **Step 2:** Update README and SYNC_STATUS with what was shown; commit
  (`git commit -m "Docs: co-op in the game's menus"`).
