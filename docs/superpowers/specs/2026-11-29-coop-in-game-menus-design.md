# Co-op in the game's own menus: main menu lobby and pause menu (design)

Date: 2026-11-29. Status: draft for the owner's approval.

## Why

Starting a session today means each player loads in on their own; the later one then "joins" (drops in) and is
moved to the host. The owner wants it to feel like a built-in co-op mode:

- a **Co-op** line in the game's main menu that opens the co-op menu;
- a **Start game** that starts the game for **both** players at the point the host chooses;
- the host can choose **a save (Continue / Load Game)**, **New Game**, or **a chapter**;
- the menu works with the **mouse pointer**;
- it **matches the game's style**;
- the co-op menu is also in the game's **pause menu**, replacing the F9 key.

## Goals

- Co-op is a native-looking line in the main menu and in the pause menu, using the game's own list, font, cursor,
  sounds, mouse hit areas, keyboard and controller handling.
- A lobby before loading: who is here, who is the host, Start game options for the host, Join a friend.
- When the host starts, the guest's game starts by itself and ends up next to the host at the host's point.
- Everything the F9 menu does today stays reachable (from the pause menu during play).

## Non-goals

- No new art and nothing copied from the game's files: only the game's own interface, driven at runtime.
- No saving in the guest's place: each game keeps saving its own way, as now.
- No change to what is shared during play.

## Anti-goals (a failure even if it works)

- Breaking the game's own menus: a missing line, a crash, a stuck cursor, or the game's own entries doing
  something else. Every hook falls back to the untouched game menu on any error.
- The guest's save moving the host's game (the join's forward-only rule stays).
- Any menu flow that can overwrite a save without the player choosing to.

## What the game offers (measured in a bot copy, 2026-11-29)

- `app.GUIMainMenu` builds its list from `selectMenuList` (a `List<app.MenuManagerUserData.Unit.Item>`, 6 shown out
  of `menuData.Items`' 7), via `setupScrollList()` into a `via.gui.ScrollList` (`ItemCount`/`ItemMax` 6, `Loop`,
  `MouseSelectType` 1, mouse via `mouseHitController`). Selection: `scrollListSelectionChanged`; decisions go to
  `onNewGame`, `onLoadGame`, `onContinue`, `onOption`, `onBonusMenu`, `onStore`.
- The list's GUI has **7** `via.gui.SelectItem`s (`si_list`, `item1`..`item6`); `item6` is hidden and holds the
  placeholder text "test": a spare native slot.
- `app.GUIPauseMenu` is built the same way (`scrollList`, `setupScrollList`, `scrollListSelectionChanged`,
  `onRestart`, `onOption`, `onKeyHelp`, `onRecord`, `onPhotoMode`, `onQuit`, mouse hit controller).
- Starting: `app.SaveLoadHelper.StartLoadAuto` / `StartLoad(obj, slot, n)` / `StartLoadDialog`, then
  `app.SceneTransitionManager.requestLoadGameJump(bool)`; `requestNewGameJump(string, bool)`; the main menu's own
  `onNewGame` (difficulty choice) and `onLoadGame` (the game's load screen).
- Third/first person at start: `SceneTransitionManager.set_isBootTPSModeFlg`, `GameRecordManager.setTPSMode`.

## Approaches considered

- **A. Our own drawn menu in the game's style** (REFramework draw calls, as the F9 menu today) with a drawn
  "Co-op" line under the game's list. Low risk; close to the game's look but not the game's own controls.
- **B. In the game's own menus (chosen by the owner).** Add a Co-op line to the game's own lists and show the
  co-op menu in the same list.
- **C. A REFramework (ImGui) window.** Easiest mouse support; looks like a debug tool. Rejected: fails the style goal.

## Design (B)

### 1. The Co-op line

- Hook `GUIMainMenu.setupScrollList` and `GUIPauseMenu.setupScrollList` (post): if the list has room, raise the
  ScrollList's `ItemCount` by one, make the next spare `SelectItem` visible and set its text to "Co-op" (the text
  child's `set_Message`). The line sits last, after Online Store (main menu) and after Quit (pause menu).
  - Main menu: `item6` is already there. Pause menu: to be checked in game; if it has no spare slot, the builder
    may raise `ItemMax` only if the list then grows by itself; otherwise see section 4 (F9 stays).
- Hook the menus' decision path (`updateInput`, or the method that calls `on<Item>`): when the selected index is the
  Co-op line and confirm is pressed (keyboard, pad or mouse click), open the co-op page instead and do not run the
  game's own handling for that input (void method: skipping is allowed by the project rules).
- The description line at the bottom (the game's help text) shows the selected co-op line's hint.

### 2. The co-op page (same list, swapped)

Choosing Co-op swaps the list's texts and count for the co-op page; Back (or the cancel button) swaps them back.
Same font, cursor, sounds, mouse and pad handling as the game, because it is the game's list.

Main menu (lobby), top to bottom:

```
            Start: Continue          (host only; the guest sees "Waiting for <host> to start")
            Start: Load Game
            Start: New Game
            Start: Chapter  (test)
            Join a friend
            Leave co-op
            Back
```

Pause menu (in play): Go to my friend, Friend's body, Co-op messages, Supplies, Join a friend, Leave co-op, Back
(today's F9 entries). The description line shows "<friend> - host/guest - <chapter>".

"Join a friend" opens a page listing online Steam friends running the mod (as today), then Back.
More lines than the list's slots: the ScrollList scrolls (`ItemCount` > visible items) — to be checked; otherwise
the page is split (a "More" line).

### 3. Starting together

- **Host (builder's call, owner may correct):** whoever presses Start is the host for that session. The `lobbystart`
  event carries it, and coop8_join.lua's own pick (time played alone) is overridden by it until the session ends
  (either player leaves co-op or quits to the menu). Both players see the Start lines; the first to press wins.
- **Friend not in the lobby (builder's call):** Start always works. If the friend isn't in the lobby (offline,
  loading, already playing), the host starts alone and the friend drops in later the usual way. Nobody's game is
  pulled out of play.
- The host's choice is sent as a reliable event: `lobbystart <kind> <detail>`, once the host has committed (a slot
  picked, a difficulty picked, a chapter picked), not when the line is pressed.
- **Continue**: host runs the game's own Continue. **Load Game**: the game's own load screen, the host picks a slot.
  **New Game**: the game's own difficulty choice. **Chapter (test)**: a list of chapters; the host starts a new game
  and is moved forward to that chapter with the chapter jump used by the bots (marked "test": it has left bot games
  stuck before). It ships in the release labelled "(test)" (builder's call); if the jump hasn't finished 2 minutes
  after the new game starts, the game goes back to the main menu with a message.
- The guest, on `lobbystart`: its menu shows "Starting with <host>...", then it starts on its own:
  - Continue / Load Game: it loads **its own latest save**; if that turns out to be ahead of the host's chapter
    (the join reports "ahead"), it goes back to the main menu and **asks the guest first** (owner's decision):
    "Your save is further along than <host>'s. Start a new game to play together? Your autosave will be
    replaced." Yes starts a **new game** on the host's difficulty; No leaves the guest in the main menu, out of the
    session (they can play alone or rejoin). Then the existing join moves it to the host's chapter and next to the
    host.
  - Any automatic new game for the guest (New Game, Chapter, or the case above) asks the same way first if the
    guest has an autosave: a new game replaces it.
  - New Game: a new game on the host's difficulty, then the usual join (both are at the start already).
  - Chapter: a new game, then the join moves it forward to the host's chapter.
- Each player keeps their own first/third person choice.

### 4. F9 and L3+R3

Removed as openers when the pause menu has a free line for Co-op: the co-op menu is then in the pause menu and the
main menu, and the drawn F9 menu code is retired (its settings file stays and is read by the new menu).
If the pause menu's list has no spare line (builder's call), F9 / L3+R3 and the drawn menu stay as the way in
during play, so every co-op setting stays reachable.

## Builder's notes

- Every hook is pcall-wrapped; on any error the hook does nothing and the game's menu behaves as unmodified.
- Text: the game's lines use message GUIDs; ours set the text element's message directly after the game's setup,
  and again whenever the game re-runs setup (language change, re-show).
- Tests: a bot copy at the main menu and in the pause menu, screenshots for the look; keyboard, pad and mouse
  selection; a two-bot lobby start for each kind (Continue, Load, New Game, Chapter).

## Open points for the builder

- Whether the pause menu's list has a spare slot like the main menu's `item6`.
- Whether the ScrollList scrolls past its GUI items when `ItemCount` exceeds them.
- The exact decision method to hook, and how the mouse click reaches it (`mouseHitController`).
- The guest's weapons after a forced new game: a guest that starts fresh and is moved to a later chapter has
  no weapons from earlier chapters (only key items are shared on join). Out of scope here; noted for later.
