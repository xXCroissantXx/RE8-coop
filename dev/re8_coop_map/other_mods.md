# What other RE Engine co-op mods do that village-coop doesn't (2026-12-15)

Read from public source and readmes only; nothing was downloaded as a release or run. "RE8 has it" means the method is in
`ref/re8-types/types.txt`, not that it was tried. "Checked in ours" means our scripts were searched for it.
No project shows a whole campaign finished by two people.

## Projects

| Project | Game | Licence | Worth |
|---|---|---|---|
| [haisuts/re9-coop-online](https://github.com/haisuts/re9-coop-online) v0.17.2 | Requiem | MIT | Most complete. Host's world loaded by the guest, boss handover, grab rescue. Journal: `MODLOG.md` |
| [timothychell/requiem-coop](https://github.com/timothychell/requiem-coop) 0.12.0-preview | Requiem | MIT | Save file handoff, scene freeze, shared pause |
| [Kegiion/RE-Multiplayer](https://github.com/Kegiion/RE-Multiplayer) | RE2 remake | MIT | Host's live state laid over the guest's load |
| [Technopigg/ResidentEvil2RemakeCoopMod](https://github.com/Technopigg/ResidentEvil2RemakeCoopMod) | RE2 remake | MIT | Game over only when both are out, saves at the same moment, menus that don't pause |
| [Maaviis/re2-remake-coop](https://github.com/Maaviis/re2-remake-coop) | RE2 remake | MIT | Cutscene gate (froze on two PCs) |
| [roxopls/dd2_coop](https://github.com/roxopls/dd2_coop) | Dragon's Dogma 2 | GPL-3.0: ideas only | Team wipe without a reload |
| [Zwtzyyy/Resident-Evil-2-Multiplayer](https://github.com/Zwtzyyy/Resident-Evil-2-Multiplayer) | RE2 remake | MIT, but ported from a closed mod: ideas only | Second real player body, enemies that target it, room loading |
| [engaged663/re7coop](https://github.com/engaged663/re7coop) | RE7 | GPL-3.0 | Mostly stubs |
| [Wombo290/REVillage-Coop](https://github.com/Wombo290/REVillage-Coop) | Village | MIT | Toolkit readme only; networking is "later" |
| Hunterjet and Aetherall mhwilds seamless co-op | MH Wilds | MIT / GPL-3.0 | About that game's own online |

Closed, not readable: claybtv's RE4 mod, the Village split-screen mod (Nexus 908), RE2 couch co-op (2938) and Party Mode
(3024), DD2gether. Nexus refuses automated reading.

## Ideas, by value for a complete campaign

1. **The guest loads the host's world.** Three projects, two ways:
   - *Swap the saved objects during a load* (re9-coop-online, Kegiion): the host collects its save sections, the guest
     starts any load, and a hook puts the host's sections in place. Guest's own file never written; inventory left out.
     RE8 has `SaveLoadManager.PreApplySaveData/ApplySaveData`, `SaveDataGameSlot.get_SaveList`,
     `SaveMarkerHolder.PrepareSave/OnEndLoadGameSlot`. Our IDs already match between games (README, "Checked live").
   - *Send the save file* (requiem-coop): guest's slot file backed up, host's put in, host's account id used as the key for
     that one load. RE8 has `via.storage.saveService.SaveService` `OverrideSaveAccountId`, `SaveLoadHelper.StartSaveAuto/
     StartLoadAuto(Object, Int32)`.
   - Evidence: re9 in 7-9 s with 0 differences on one PC; over Steam some guests got it and two sessions never did.
   - **Tried in RE8 on the bots 2026-12-15: the in-memory swap works** (see "World loading, tried" below). The questions in
     the next line are answered there.
   - Unknown in RE8: whether `PrepareSave` can be called out of turn, size, account binding, first / third person sections.
   - Traps: swap during a load, never live; don't reuse objects from an earlier load; managed strings and arrays need
     `add_ref_permanent`; `set_field(0)` on a Boolean reads back true; don't capture while the host isn't in play.
2. **Game over only when both are out.** The one who bleeds out comes back beside the standing friend (re9: 30 s, 35 %
   health); only both down reloads, and the guest reloads the host's world (needs 1). Ours: 90 s, then a real death.
3. **Scenes that start together.** Let the game's own call through, then freeze both copies and release them together.
   Holding the call itself broke requiem-coop and froze Maaviis on two PCs. Always with a timeout. RE8: no freeze call
   found on the event types; try `GlobalService.requestPause` during a scene first.
4. **One player's pause.** Either share it (requiem-coop) or don't let menus pause (Technopigg). Checked in ours:
   nothing handles it. RE8 has `GlobalService.requestPause/requestReleasePause`, `PauseProxy.get_isInGameFullPause`.
   Trap: one release too many left dd2_coop frozen for good.
5. **Small guards** (checked in ours: none of them exists)
   - "Go to my friend" refuses a friend who is falling, down or stale (re9's host fell through the world).
   - A downed player's enemies go to the standing one. Boss: only to a game that has it spawned.
   - A boss copy stuck at 1 health: `IEnemyOrder.removeForbidDie` before the friend's kill.
   - A friend's hit ends a grab: `GrappleEventController.forceEndGrapple` (done 2026-12-15; `interruptGrapple` does nothing on a lycan's).
6. **Load the friend's area before a long warp:** `AsyncFolderControlManager.requestActivate`, `isAllActiveKeyReady`
   (README, item 6). Release what was requested: too many rooms broke Zwtzyyy's lighting.
7. **Friend's presence:** footsteps and breathing (re9 replays the trigger through the listener's own container with the
   copy as source; `WwiseContainerApp.trigger`), flashlight (`PlayerHandLight.get_isHandLightOn`).
8. **Same save moment:** when the host saves, the guest's game saves too (`SaveLoadHelper.StartSaveAuto`).
9. **Enemies that really target the friend:** needs a body with a character's parts and a push every frame. Large; our
   "nearest player's game runs it" already gives most of it.

Nobody syncs the hidden difficulty; ours could (`RankManager.RankSet`).

## Tried by others and failed

- Waiting for the friend's scene answer without a timeout; blocking the game's play call.
- `Scene.TimeScale = 0` as a pause: animation stops, game clocks run on.
- Enemy health set to 0 as a remote kill (RE2): the zombie stands idle.
- Starting the guest with a new game in the host's chapter: wrong items and enemies.
- Faking the friend's bullets, or giving the copy's weapon to the game's muzzle effect: crashes.
- Inventory changes and scene jumps from REFramework callbacks crashed a third to a half of the time; from inside a game
  GUI update they ran clean (re9).
- `set_field` with a managed object into another object: crash later; use the game's setter.

## World loading, tried (2026-12-15, bots only, nothing shipped)

Result: a guest's game loads the host's live world, chapter included, with no save file read from the host or written.
Test scripts: `dev/bottest/t_world_load.py`, `t_world_load2.py`, `t_world_menu.py`, `wl_cmp.py`, `snip/wl_*.lua`.

**Host, any time:** `SaveMarkerHolder.RegisterSaveDataFromSingleton(m)` for the 30 managers (list in `snip/wl_snap.lua`), then
`PrepareSave(ref slot)` into an `app.SaveDataGameSlot` of our own (the ref = the address of element 0 of a
`System.Object[1]`). 2 ms, ~800 to 1450 sections, nothing written. Without the registering, the managers' records (story,
quests, inventory) are missing.

**Text copy** (`snip/wl_ser.lua`): ~32,000 values, 90 ms to write, 90 ms to rebuild, round trip identical. 577 KB, 64 KB
deflated. Plain data apart from: `GameObjectRef` (a Guid, copied as bytes), `NodeIDRef` and `WwiseSavableSetStateParam`
(get/set calls), `via.GameObject` fields in enemy records (left null). Generic types (`List<T>`, `SaveDesignatedConvertList`)
can't be constructed from Lua: `MemberwiseClone` a live one, then `.ctor()` for lists.

**Guest:** start any load of its own (`StartLoadAuto` + `requestLoadGameJump`); in a pre-hook on
`SaveLoadManager.PreApplySaveData`, build everything first, then `Clear` the loaded `SaveList` and `Add` the host's sections.
~215 ms, hidden by the loading screen. Order of a load: StartLoad, LoadViaStart, LoadViaEndWait (list filled),
requestLoadGameJump, PreApplySaveData (rooms, managers), ApplySaveData (list emptied).

**Kept from the guest's own save:** inventory, item box and money, game record, tutorials, files, recipes; and in the
player's record health, weapon and upgrades (place and camera are the host's).

**Measured:** host slot 4 (Chapter2_2), guest's own slots 1 to 4 (Chapter2_1 and 2_2).
- Plain load: 608 of 1443 sections like the host's. With the swap: 1429 to 1435, none missing. What is left: the 7 kept
  ones, play time, list orders, objectives already shown.
- The mod's own world check: 733 differences in the guest's own world, 0 after a swap (it had fixed 2 doors in that session).
- With a crate broken live by the host (in no save) it was gone in the guest's game too; the world check then showed 2 to 4
  differences after 28 s (not traced).
- 9 swaps, one from a freshly started game's main menu, no crash; a plain load afterwards gives the guest's own world back.

**Built into the mod the same day** (`coop8_hostworld.lua`, `SYNC_STATUS.md` "The host's world for the guest"). What was open then:
- Sending ~64 KB over Steam (reliable, in parts) and a hash check; the tests copied the file on one PC.
- The guest autosaves after a load: on a real install that would write the host's world into the guest's autosave. Needs a
  decision (block saving while in a host's world, or a co-op slot). The bots' saving is blocked, so this was not seen.
- Version or DLC mismatch, a host in a cutscene or boss fight, a host playing as Chris, a guest with no save at all.
- The guest's kept inventory against a story that is further on or back (key items).
- Only Chapter 2 was tried.

## claybtv's RE4 mod 1.1 (2026-12-26, nexusmods residentevil42023/mods/8619)

From its public page, changelog, comments and pictures; not downloaded, its Discord not read. Closed: its permissions forbid
converting it to other games and need the author's yes for changes or assets, so ideas only.

- Two players. Main story, Separate Ways, The Mercenaries (bonus bosses, endless, leaderboards); a versus mode announced.
  Room list, room code, Steam invite; voice and text chat; own save files; a small server for rooms, chat, bans, versions.
- 1.1 fixed: saving in co-op, voting to skip cutscenes, crashes, an invite restarting the game.
- Players' comments: cutscenes couldn't be skipped (1.0, the most common), co-op too easy, difficulty mods don't work with it,
  a chapter that doesn't move on, a lift at the end of chapter 9, bosses that stand still, player 2 not taking damage.
- Not in ours: enemies that get tougher with more players (and the hidden difficulty, `RankManager`, still runs apart in each
  game), a shared Mercenaries result (each player's kills and points), a vote to skip (ours: one skip skips for all), a room
  code, chat, a chapter picture in the lobby.
