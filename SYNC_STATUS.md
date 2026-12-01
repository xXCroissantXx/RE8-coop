# village-coop: what is shared between the two games

Kept up to date while testing. "Bot-tested" = checked with two copies of the game on one PC; "owner-tested" = seen
by a person playing. Evidence and details: `coop-anything/games/resident-evil-village/NOTES.md`.

Last update: 2026-12-01 evening, v0.5.5 in testing (enemies: the other game's copies played back at the friend's moment - no rubberbanding, no jumps - with the real ones' jaws, and their deaths; a lycan goes for the nearer player, sooner, and turns on whoever hurts it; lycan grabs seen by the other player: the grabbing lycan's copy no longer stuck on a roof, and posed like the real one; the streamed poses - grabs, ladders - blended instead of stepping 15 times a second; a lycan's roar no longer leaves the other game's copy frozen in a pose, sunk into the ground). Before: 2026-12-01, v0.5.4 (third person's aiming pace matched to first person; a friend who loads a save while down isn't held down any more; the lycan grab borrowed from the pool tried and left out). Before: 2026-11-30 late, v0.5.3 (after the playtest: weapons, maps and parts each your own, key items still handed over; the story never moves back; after a load the story waits 6 s and props follow two at a time; only cutscenes pull the friend in; joining a session whose host plays starts your save; your character's head hidden in first-person moments). Before: 2026-11-30 evening, v0.5.0 (the story's item boxes: key items and the weapons record leave them alone; Give an item; the friend marker with health; a Restart keeps the game's values). Before: 2026-11-30 17:30 (characters: Ethan, Chris, Rose, Heisenberg, each on their own skeleton with their physics, face and guns; you see yourself as yours in third person). Before: 2026-11-30 11:08 (discarded ammo goes to the friend), 10:45 (your character: who the friend sees you as), 08:30 (hanging item cages shared). Before: 2026-11-28 11:45 (overnight: key items in the inventory shared; village walked past the barn and the lords' meeting with both stories identical at every step).

## Shared now

| What | How | Tested |
|---|---|---|
| Friend's body (walk / jog / crouch, position, facing) | `coop8_ghost.lua`, samples ~30/s, 0.15 s behind | owner-tested (earlier) |
| Friend's body hidden in cutscenes | ghost hides while any scene runs | bot-tested |
| Story steps (all flows of a chapter) | `coop8_story.lua`: `flow <name> <node>`, follower walks node by node, only once settled after a load (6 s in play); a step this game is already past is dropped, never jumped back to (v0.5.3: playtest 2026-11-30, the owner's c02_1_Main was put back 700 -> 550 and the cellar scene's lycans came out early) | bot-tested, owner + bot 2026-11-27; `t_flow_step`, `t_flow_back` (v0.5.2's script jumped bot B back, this one doesn't) |
| Chapter changes | `chapter <from> <to>`. Since 2026-11-29 no game jumps chapters by script (the scripted change loads the story but not the map: playtest, a grey world); a game behind is told to play on, and follows the friend's story once it gets there itself | bot-tested 2026-11-29 (`t_no_chapter_jump`, `t_chapter_back`, `t_chapter_wait`) |
| Cutscene skip | `skip`: one player skips, the friend's same scene skips | bot-tested |
| Doors (open / ajar / shut, angle) | `coop8_world.lua`: `door ...` | bot-tested, owner + bot (two doors) |
| Story props ("gimmicks": curtain, traps, roller, notes...) | `coop8_gimmicks.lua`: `fsm <prop> <state>` | bot-tested |
| Every saved prop (game's own PropsBehaviorTreeSave list) and every interactable prop: drawers, cabinets, closets, wells, boxes | `fsm`; re-sync `fsmsync` (done states only onto untouched copies) | census: 0 differences left except cutscene actors and crates |
| Door locks (one-way bolts, key doors): unlocks only | `door ... locked`, re-sync `doorunlock` | 15 locked in each game, 0 different |
| Enemies brought out | `espawn <spawn point>`; a refused request is asked again every 4 s for 2 minutes, and dropped once the friend's game finished that enemy | bot-tested, owner + bot (animals, villagers, goat). Cause of the misses found 2026-11-28: each enemy kind has a fixed pool (8 lycans); lycans the story ends while awake are only put back once the player is far away, so the next wave can be refused until then |
| Enemies / animals finished | `edone <spawn point>` (asleep ones; animals awake too) | bot-tested 2026-11-27 |
| Enemy health and deaths | `ehp` / `ekill` | bot-tested |
| Enemy movement near the friend | snapshot `e ...` lines, the nearer player's game runs it. Never the Duke (em4070, him and his carriage): in the owner's castle save (slot 4) bot A's game took its Duke over from B's (his AI off, moved by the other game) though his shop is each player's own; since 2026-11-30 (after v0.5.0) he is never sent nor taken, and still comes out in both games. Played back, not chased (2026-12-01; owner, watching the bots: "the lycans seem to have a little bit of rubberbanding and then also sometimes their jaw gets stretched back"): each line is kept with its time on the friend's clock, and the copy is put where the lines say the enemy was at the moment the friend's body is drawn (0.15 s behind), blended between the two lines around it, with the clip and layers of that moment; its own clip doesn't move it (MoveController root motion scales 0) and it isn't pushed out of what it overlaps (MoveController adjust off), both given back as they were when it stops being a copy (also when the game takes its body away: pooled lycans come out again on the same objects). It is placed just before drawing, after the game's MoveController and physics: placed at the end of the frame, the next frame's MoveController took the move as one of its character controller, swept it, and drew the copy where the capsule stopped (a roof's edge, a wall the friend's lycan had broken there) or pushed it out. With no player out (a scene parks ours at the origin) copies aren't moved, but still given back when due (a scene starting, the friend's lines stopping); one parked in the pool stays there. The enemies' lines go nearest first, 3000 bytes at most (a snapshot over CoopNet's 6000 is dropped whole). The capsule follows by its own sweeps; one held more than 4 m off, or 1.5 m off for 0.4 s, is warped (app.MoveController.warp). Extra layers (a lycan's roars and head on layer 3, its face on layer 5) mirror the runner's: each goes with its frame, blend, joint mask and blend mode (`L<layer>:<bank>:<clip>:<frame>:<blend>:<mask>:<mode>`; a roar is additive - played as an override, the copy's jaw and hips took the roar's own values); one the runner's lines leave out for 0.2 s is let go (blend 0); a clip this game plays on a copy by itself (its AI off) is kept at blend 0; a copy handed back gets its layers let go first. The jaw goes with each line (`J:x:y:z:w`) and is put on the copy: a lycan's jaw isn't its clips' alone (17 degrees off for 15 s on the same clip); a joint lookup that missed (a body not set up yet) is made again a second later, not kept for good. Before, in a barn fight measured where drawn (bot B's copies of A's lycans): 11% of moving frames stepped back, speed 0.0-3.1 times the real one's frame to frame, jumps of 0.5-3.6 m in one frame up to 31 times in 30 s, jaw 21 degrees off; now 0%, 0.83-1.18, none, 0 degrees (median). Before (2026-12-01, owner: after a grab the lycan "would slide some times tposing in the ground"): a copy held a roar on its last frame at full blend for good, or played it with mask 0 (the whole body) instead of the runner's 7 (upper body) - the roar ends crouched, so the hips went to the ground: 45% of the copies' hip readings 0.3 m or more off the real ones' in a barn fight, 0% now | bot-tested (standing lycans; moving fights in the barn 2026-12-01: `t_barn_smooth.py` 5/5 (v0.5.4: 1/5), `t_barn_follow.py` 4/4, `t_barn_unstick.py` 3/3 - a copy put on the roof drawn on its line at once, its capsule warped down; before 6.5 m off for good; the copies' hips against the real ones' and `t_puppet_layers_release`: blend, mask, mode, frame, let go, this game's own roar kept off; `t_puppet_anim` 99% the same clip; `t_enemy_lines`, `t_puppet_root_restore`, `t_puppet_offplay`, `t_enemy_jaw_retry`); the Duke: `t_merchant_own` in both games in the castle (bot A's held Duke handed back at the reload) |
| Going down and getting revived | `coop8_revive.lua`: `down` / `up` / `gameover` | bot-tested once |
| The same pace in first and third person (owner 2026-12-01: "the third person walking speed should be matched to first person") | `coop8_pace.lua`: nothing sent. Both modes walk at the game's same speeds except while aiming: third person's AimSpeedRate is 0.5, first person's 0.9; in a third-person game Ethan's is set to 0.9 (the game's value put back on a scripts reset) | bot-tested 2026-12-01, real keys in bot B: aiming walk 1.29 -> 2.32 m/s (first person 2.22), aiming back 1.17, aiming sideways 2.29; `t_tps_pace` in both modes |
| Catching up after a link restart | `hello` -> every script re-sends its state (`flowsync`, `fsm`, `door`, `espawn`, `edone`) | owner + bot 2026-11-27 (bot caught up 300 -> 700) |
| Co-op menu (F9) | `coop8_menu.lua` | looked at in the bot window |
| Friend's gun in hand (model on their body) | `coop8_weapons.lua`: `wequip`; skeleton and effects borrowed from this game's copy of the same gun | owner's game, screenshot 2026-11-27 |
| Friend's gun sounds (shots, reload, mechanics) at their position | `wsnd <gun> <trigger>` played on this game's copy of that gun's sound container | owner's game: sounds played |
| Friend's muzzle flash and smoke | `wshot`, the gun copy's own effect manager | owner's game, screenshot |
| Friend's arms: gun held / aiming | `wpose <clip> <bank type>`, upper-body layer on the friend's body | owner's game, screenshot |
| Friend's body: aim up/down (spine bend), knife swings, attacks on the legs too | `wpose` / `wlegs` clips with bank type, pitch in the body sample. Since 2026-11-29 the spine bends only while aiming, about the body's own side axis (it tipped sideways before); a first-person stab goes out as the third-person stab (AimAttackC 2152), left / right slashes as 2150 / 2151 | owner's game, screenshots; `t_bend.py`, `t_fp_guard`; owner checked the stab and the lean on the bots 2026-11-29 |
| Friend's head looks where they look; friend blinks | Look yaw and pitch from the friend's body in the sample (`lookYaw` was always 0 before); not aiming, only Neck_1 / Head turn (like the game's third person). Eyelids blink between the places read on third-person Ethan's face, every 2-5 s. The head look's and aim bend's joints go with the body they were taken from: in v0.4.2 a load here built the friend's body again but kept turning the old body's joints ("set_LocalRotation" thrown ~120 times a second, head still, until the friend restarted; fixed 2026-11-30) | `t_headlook.py`, `t_blink` (both ways), `t_look_after_load.py` |
| Friend's body's mesh parts (hood, jacket, hand) | `gparts <mesh>:<off parts> ...` from a third-person game; a first-person game used to show every part (the hood through the jacket) | `t_ghost_parts`, screenshots before / after |
| Your character (who the friend sees you as) | `coop8_menu.lua` "Your character" (F9 and the pause menu's Settings): Ethan, Chris (coat, tactical gear, night vision: a "Chris" page), Rose (Shadows of Rose), Heisenberg (`COOP8_LOOKS` in `coop8_ghost.lua`); event `look <key>` when it changes and in the re-sync. The friend's body asks for that character's files and, once loaded, is built again as them: the character's first mesh is the animated root (its own skeleton: its proportions, lifted by its leg length; Ethan's clips drive the joints it shares), its other meshes follow it. Its own chain (hair, Rose's jacket and hood), Moreau's gallery coat chain on Chris's and Heisenberg's coats (their GPU cloth asset can't be set from a script), a coat flare over Chris's holster, the game's three joint-constraint layers (twist, muscle, own: Ethan's body had none), its facial idle clip (blinks; Heisenberg has none). Before (v0.4.4) the meshes copied Ethan's skeleton, and joints sharing his names (Rose's jacket and hair) took his places. A key this version doesn't know is Ethan. A file probe the engine refuses counts as not loaded (and is logged with where it failed): unprotected, it failed every frame and no later pick was ever built (bot B 2026-11-30, after a pick 50 ms after another) | bot-tested 2026-11-30 (`t_look_list`, `t_look_menu`, `t_look_send`, `t_look_recv`, `t_look_rebuild`, `t_look_e2e.py`); every character looked at from four sides in a first- and a third-person game; coat bones swing 16-47 degrees on a turn, eyelids 26-29 degrees |
| Your character's guns | `coop8_weapons.lua`: whoever the friend's character is, it holds the friend's real gun (built with its sounds, muzzle flash and smoke, and its upgrade parts as the friend has them: `wparts <object> <off parts>`) at its hand joint; `wback <mesh> <off parts>`: their first stowed long gun, slung across their body's back as itself. In third person our own gun in hand stays the game's model (our character's body follows our player's joints, so it is in their hand) and our stowed long gun is slung on our back as the friend sees it (owner 2026-11-30: "he is using his weapon kits not the guns I actually have"; v0.4.5 to v0.5.1 drew the character's own weapons of the same kind instead) | bot-tested 2026-11-30 (`t_look_guns`: the LEMI in hand and the M1897 on the back for all six characters; `t_self_guns`, bot A in third person); looked at from bot B: Chris, Rose and Heisenberg hold the LEMI in the right hand |
| Your character's animations | the character's own third-person motion bank when it has the friend's weapon type (Chris: `ch01_2100bank`, his knife and machine gun; Rose: `ch01_6000bank`, her handgun and shotgun), Ethan's otherwise (`use_bank_for`, on each weapon type change); same clip ids and bank types as Ethan's | bot-tested 2026-11-30: Chris's aim (2101) and knife guard (2311) from his own bank; rapid picks soak (18 picks in each game, no errors) |
| Lei and treasures lying around | always each your own (`coop8_items.lua` each_own: app.ItemCategory Money 8, Treasure 12): the friend's pickup neither takes one out of your world nor puts it in your bag | bot-tested 2026-11-30 (`t_kit_rules`: Lei, Crystal Fragment, Pigeon Blood Ruby each your own; ammo, weapons not) |
| Your Lei, weapons and upgrades across worlds | `coop8_kit.lua`: a record (reframework/data/coop8_kit.txt, per inventory) of your Lei, weapons, upgrade levels, attachments and full-upgrade flags, following the inventory in play; put back after a load you chose (SceneTransitionManager.requestLoadGameJump: Continue / Load Game) once in play (Lei set, missing weapons added with createItemCore + Inventory.addItem, levels and attachments set, makeCustomParameter + applyCustomizeParameter); a New Game (requestNewGameJump) starts it fresh; other loads (a retry) keep the game's values | bot-tested 2026-11-30 (`t_kit_load.py`: after A loaded a save with 380 Lei, LEMI level 0 and no GM 79, it had the recorded 880 Lei, level 1 and the GM 79). Not tried: a real retry after a death (whether it goes through requestLoadGameJump), attachments |
| The story's item boxes (each game's own) | Village has no item box a player opens. app.ItemBoxManager holds 4 boxes (app.ItemBoxName Box0-3) that the story uses when it takes your things away for a while: InventoryManager.moveTo(box) copies the bag's items and Lei into the box (the items leave the bag a moment later), moveFrom(box) gives them back; app.InventoryItemBoxMap pairs each inventory with its box (Ethan's -> Box0, Chapter2_1 -> Box1, Chapter2_3 -> Box2, Chapter3_2 -> Box3). Each game does that with its own story, so nothing is sent; but the key items watcher read it as every key item "used up" (the friend's game took them out of its bag) and the weapons record (coop8_kit.lua) followed the emptied bag. Now a key item gone into our inventory's box is noted and not sent, nor is its coming back; the record waits while every recorded weapon is gone from the bag and one is in the box (and a load we chose waits to put it back). moveFrom called from a script crashed bot B: the mod never calls either | bot-tested 2026-11-30 (`t_story_box.py`: B's own bag into its box with the game's moveTo; before the fix A lost its 3 key items and B's record its 3 weapons; after: both kept, the stand-in load waited, the stand-in give-back sent nothing; `t_kit_rules`). Not tried: the story's own strip in a real chapter |
| Give an item | `coop8_items.lua` coop8_items_give, the co-op menu's "Give an item" page (pause menu and F9): our supplies that a drop may carry (ammo, healing items, crafting materials; not treasures), one / half / all; taken out on the game's update (`Inventory.reduceItem(id, n, false, false)`: up to n, a whole stack goes) and only what left is sent as `idrop <token> <item> <n> <x> <y> <z> give`: the friend's game puts it in its bag (a v0.4.5 game does too: a drop from "another chapter"), a full bag sends it back (`idropok <token> back`); not while the friend isn't linked | bot-tested 2026-11-30 (`t_give_rules`, `t_give_menu`, `t_give_e2e.py`: 5 bullets B -> A; A's bag full: B's 2 herbs came back) |
| Friend marker and health | `coop8_marker.lua` (owner: smaller, in the game's style, and "stationary above the friends head"): a small chevron over the friend's head from 10 m, only while they're on the screen (nothing at its edges), at a steady height (their head's, eased), tinted by health (off-white, amber under 60 percent, red under 30), the distance over it; the name (the session's other player, the direct-link Steam friend from CoopNet's `peerName=`, their character, or "Your friend") and a hairline of health while you look their way; red "DOWN" while down. Hidden in cutscenes, loading, F9, and on every game screen that holds the GUI manager's exclusive list (`exclusiveArrayLastIndex` > 0: the typewriter's save screen read 1, play 0), the pause menu, the inventory, the shop, the map; setting When far / Always / Off. Health: `coop8_revive.lua` sends `hp <share>` quietly on a 2 percent change (whole percents, looked at every 0.5 s), every 10 s and in the re-sync | bot-tested 2026-11-30 (`t_marker` in both games: ahead, behind and off the screen (none), beside, Always, down, tints, names; `t_hp_e2e.py` 3/3; screenshots of bot B: the edge arrow (before the owner's last change) and the name, hairline, "23 m" and chevron over the friend) |
| Friend on the game's map | `coop8_marker.lua` map_place: the map screen (app.GUIMap) keeps our icon (playerIconPanel) where we are on its 1920 x 1080 layout and pans and zooms the map under it; its coordinates are the world's (x, z) x the map data's areaMapBaseScale (3.2: movePosition is -3.2 x our position when centred on us, measured indoors and out), shown x worldMoveScale (the zoom); +x right, +z down. The friend's dot (with a notch the way they face, and their name) goes that far from our icon; off the map's frame, an arrow at its edge | bot-tested 2026-11-30 (`t_marker` M8 with a stood-in map; bot B's map with bot A in the house 20 m off: the dot on that house, screenshot) |
| A Restart keeps the game's values | `coop8_kit.lua`: GUIPauseMenu.onRestartDecide / GUIGameOver.onRestart (and the DLC's) mark the next load within 30 s as the game's retry: the record follows the game's values (Lei back to the checkpoint, as in the game) instead of being put back | `t_kit_rules` (the decision). Not tried: a real death's retry (a bot can't be killed by a script: the manual hit didn't take) |
| Your character in your own third-person view | `coop8_ghost.lua` update_self: the character's meshes on our player's own joints (SameJointsConstraint: the game's animation, IK and our gun fit), its chains and face, our player's third-person Ethan meshes off (on again for Ethan, first person, cutscenes); its head parts (face, eyes, hair, head gear) hidden while the camera is within 0.45 m of the head joint (first-person moments of a third-person game, v0.5.3) | bot-tested 2026-11-30 (`t_look_self`, `t_self_head`: Chris (tactical gear) with eyes, 3 head parts hidden at the head and drawn again; bot A in third person) |
| Characters' hair colour | `coop8_ghost.lua` tint_hair, `COOP8_LOOKS` hair: Rose's and Heisenberg's hair materials have no colour of their own (BaseColor 1, 1, 1; Ethan's carries 0.53/0.40/0.30, Chris's 0.6 grey): the game colours them where it builds them, and built from the files they drew pale, white-blond strands (owner 2026-11-30: "roses hair is messed up for her model"). Their hair materials (not Rose's cap) get dirty blonde (0.70, 0.53, 0.36) and dark brown (0.30, 0.22, 0.16) once loaded, on the friend's body and on our own | bot-tested 2026-11-30 (`t_look_hair`, `t_look_self`); looked at from bot B before and after |
| Friend's gun when this game doesn't own that gun | `wres`: model, skeleton, effects and sound container built from the friend's resource paths | bot test (forced paths) |
| Interactions seen on the friend's body: doors (reach gesture), pickups, drawers, ladders (full pose incl. fingers, blended since 2026-12-01) | interactables: `InteractNormal`, `InteractDrawer`, `InteractHold`, `InteractRelease`, `InteractItemGet`, `InteractFile`, `InteractInsight` (snapshot counts `InteractedStartNum/EndNum`) |
| On-screen goal (objective) | `coop8_goals.lua`, event `goals <seq> <keys>` when the set shown changes; the other game takes away goals the friend doesn't have (`ObjectiveManager.unregisterObjective`) and adds the friend's through their `app.Objective.addObjective()`. Old messages ignored by seq | bot test 2026-11-27: added and removed in one game, mirrored in the other, no bounce |
| Items lying in the world (`app.Spawn.ItemSpawnInfo` in `*_ItemSet_*` folders) | `coop8_items.lua`, event `ipick <placement> <item> <count>`; re-sync sends every completed placement. Key items (app.ItemCategory KeyItem: keys, crests, the chain cutter) go to both inventories, unless already owned (InventoryManager histories); weapons, maps, upgrade parts, recipes and hints stay in each world for each player (v0.5.3: a weapon put in the bag by script froze one pick-up and came before both crashes of the playtest), nothing is handled while a scene runs here. Supplies: F9 "Supplies" = One shared world (default: picked up once, gone for both) or Each your own | bot test 2026-11-27: bot picked a herb, gone in the owner's game; bot's key item added to the owner's inventory |
| Key items handed over by the story or used up on a lock / puzzle | `coop8_items.lua`: the KeyItem part of the inventory compared every 1 s in play; `ikey + <id> <n>` (friend adds it unless held or ever held), `ikey - <id>` (friend's copy taken out); re-sync sends every key item held | bot-tested 2026-11-27 night: use-up, gain and re-sync each mirrored in the other copy, no bounce |
| Discarded items go to the friend (Discard to give) | `coop8_items.lua`: Village lets only ammo be discarded (item data: `BasicSpec.CanDiscard` true for the Bullet items only). The real Discard (context menu > Discard > "Discard item?" Yes) runs none of the `GUIInventory` discard methods a hook could see, nor `Inventory.removeItem`; at the Yes the entry is marked `isReserveOnRemove` / `IsHidden` and it goes when the inventory closes. So while the inventory shows (`GUIManager.isShowingGUIInventory`, 5 looks a second): the discardable items' totals at opening and each entry marked; once closed, an item's discard is what was marked, at most what left the bag. Event `idrop <token> <item> <count> <x> <y> <z> <chapter>` (only while the friend is linked); answers `idropok <token> got` at once, then `ground`, `bag` or `back`. The friend's game puts it on its ground at our spot with the game's enemy-drop call (`ItemSpawnInfoHolder.RequestEnemyDrop`) when the chapter is the same, the spot is within 30 m, one area's drop pool is loaded with an unused one and fewer than 3 of ours lie there; a drop not out in 3 s is taken back on its slot (`IsRequestEnemyDropCancel`, `cancelRequestOption`, `ResetRequestEnemyDropCancel`) and goes to the bag; the bag is `createAndAddItem` on the game's update (like key items) when `Inventory.canAddItem` says it fits. A full bag or a non-supply comes back to us; a drop never acknowledged comes back after 90 s of the friend being there; an acknowledged one never by itself. A joining game sends and answers drops (and its character) too (`coop8_join.lua` ALLOW). Enemy-drop slots (`ItemSpawnInfo_EmDrop_NN`, in ItemSet folders) are left out of `ipick` now: the same slot name holds different drops in the two games | bot-tested 2026-11-30: `t_drop_rules`, `t_drop_recv` (ground / bag / far / other chapter / key item / repeat / full bag), `t_drop_send`, `t_drop_back`, `t_drop_cancel`, `t_join_allows`, `t_drop_e2e.py`, and `t_discard_ui.py` with the real inventory and real keys (30 bullets discarded in B were in A's bag); reviewed (the review's give-back and join findings fixed). The village start's drop pool has no ammo, so there ammo goes to the bag |
| Following the friend between chapters | by playing on only (see Chapter changes); forward only | bot-tested 2026-11-29 |
| Cutscenes the friend starts | `coop8_story.lua`: a scene is sent only once it runs and can be skipped (v0.5.3: a book, Rose's crib or carrying her stays the player's own); replays the friend's scene here: never one this game has played; since 2026-11-29 always (no distance limit), the player pulled to the friend and this game's story caught up first, never into another chapter's scene; skipped after 120 s if still running | `t_scene_rule` (the decision; not walked through again) |
| Breakable crates | `coop8_gimmicks.lua`, event `crate <name@x,y,z>` when the LIVE crate's tree goes to "Broken" (crates are pool objects: a stale copy can stand on the same spot); the other game breaks its live crate the knife's way (`PhysicsRigidbody.startBreak`: pieces, drop, spot finished), now or once it is live; re-sync sends every crate broken this session. The drop is an item placement, shared by `coop8_items.lua` | bot-tested 2026-11-29 (`t_crate_live`: send, receive, what's drawn; spot stays finished after leaving and coming back) |
| Hanging item cages (`sm83_207` at `PropsSpawnInfo_ItemBoxHangingCage_<n>` spots) | `coop8_gimmicks.lua`, event `cage <chapter>/<folder>/<spot>` (the chapter folder from the spot's folder path, then the folder's name and the spot's name: the same in first and third person, and kept apart from a later chapter's copy of the village, which can reuse the names) when a cage spot's `PastSpawnItem` turns true between two looks in play (its cage fell, broke and dropped its supply). The other game notes it, and once its cage hangs there, it is in play and settled after a load, hits it with the game's manual damage (`PropsDamageController.addManualDamage` from its player): the cage falls, breaks and drops the same way, 40 m away too; again every 5 s until it is broken, for up to 30 min (a re-sync starts the wait again). More hits while a cage falls change nothing (measured). Nothing is sent back while the friend's break is on its way. `PhysicsRigidbody.startBreak` (the crates' way) shattered a cage in the air and, 40 m away, left it half-broken (no supply, spot not done). Re-sync sends every cage broken this session. The supply is an item placement, shared by `coop8_items.lua`. Not sent: a cage broken in the half second before a chapter change's transition | bot-tested 2026-11-30 (`t_cage_send`, `t_cage_recv`, `t_cage_pending`, `t_cage_resync`; live: a cage broken in bot A came down in bot B's game 1 s later, and again when B reloaded its save); reviewed. Not tried: a real gunshot or explosive (the bots can't aim up), a later chapter's village |
| Key items placed in puzzles (the village gate's crests) | `useslot <gate@x,y,z/slot>`: an item-use slot (`app.ItemUseCheckParam` under a set model) reached Success, the other game runs RemoveItem -> Success; `prog <gate@x,y,z/picture> <n>`: the crest picture's progress. With every slot placed the gate opens by its own flow (colliders switched). Forward only; re-sync | `t_useslot`, `t_pe_noback`, walk test through the gate; owner walked both bots through 2026-11-29 |
| Catching up after one game loads a save | that game says hello once settled, the friend answers with its whole state (forward only) | bot B reloaded an older save: the gate the friend had opened opened again by itself |
| Boss fight: Moreau (Chapter2_4) | same as enemies: `ehp` health, `ekill` death, AI run by one game (host on ties) | bot-tested 2026-11-28: damage from either game matched in both (22400, 19400), a kill in one killed it in both, same story steps and death scene in both |
| What the friend carries (the baby at the start of the game) | `coop8_carry.lua`: `wcarry ...` with the carried object's meshes, joint, bank and clip; built on the friend's body (face animated with the body's bank); poses re-sent on re-sync | bot-tested 2026-11-28, screenshots of both games |
| Going down (revive) | `coop8_revive.lua`: the downed player falls (clip 800) and sits on the ground (clip 305 held on frame 3, like Molded Together's sitting pose in RE7), in their own game and on their body in the friend's game; standing again on `up`. v0.5.3: a lycan's kill grab is an event action on our player (app.EventActionController, owner ch1300g54_00_EventPlayerWork) that never ends once its game over is refused; the action active when we go down is ended with EventActionController.endForceActiveTask() when we get up (owner 2026-11-30: "It didn't actually bring me up"). v0.5.4: a game whose player is gone while down (a load) sends `up`; a friend's down with no `up` / `gameover` for 100 s is dropped every frame and before our own fatal hit (it was checked only when we went down, which a friend's down prevents: bot B kept bot A down 10 min after A loaded a save, A's body sitting, B's revive off) | bot-tested 2026-11-28 with screenshots; 2026-11-30 `t_revive_grab.py` in the barn fight (third person: grabbed down by the lycans, up, the action ended, walking again 0.94 m; before the fix 0.00 m on clip 0); 2026-12-01 `t_revive_lost_up` (fails on the old behaviour: no `up` sent, a 105 s old down held) |
| Lycan grabs, seen by the other player | The grabbed player's body: the pose stream, as on ladders (their main joints, 15 times a second, while the grab's controller ch01_0000_ch1301gNN_00_A drives their layer 0). The lycan: while an event drives its layer 0 (a grab: Jacked, on the grab's own bank 0 clip 0, which the other game can't play: the grab's list is loaded only where it runs, and its own bank 0 clip 0 is another clip) the game that runs it sends its pose (`ep <id>` lines: offset and hip positions, 25 joints' rotations; at most 2 a snapshot, the nearest its player, so a snapshot stays under CoopNet's 6000 bytes), and the other game puts it on its copy just before drawing (after a scan of its own that frame, not while loading) and leaves the copy's own clips alone; its copy follows it to the grab (the stuck-copy warp above). Both poses are blended (owner 2026-12-01: "the animations for the other person being grabbed appear jittery"): kept with the friend's clock and put on as they were at the moment the friend's body is drawn (0.15 s behind, like its place), between the two around it, instead of stepping 15 times a second. After the grab, the lycan knocked back plays its own clips again, with its roar layer mirrored (see the row above: it used to slide on, frozen and sunk into the ground) | bot-tested 2026-12-01 in the barn fight, A grabbed by g40, g46, g52, g65: `t_grab_view.py` 4/4 (compared at the moment B draws: B's copy of A's body within 2 degrees of A's, median of the worst joint; the lycan's copy within 3 degrees and 0.03-0.59 m of A's lycan; before: the copy on its roof 11-12 m away, 87 degrees off), `t_ghost_pose_smooth` and `t_puppet_pose` (a pose stepping 15 times a second shows in between in 68-74% of frames; before 0%), `t_pose_interp`, `t_enemy_pose_fmt`, `t_enemy_unstick`. Not seen in a playtest yet; other enemies' grabs (castle, factory) go the same way but weren't tested |
| Enemy hits and deaths, seen by the other player | A copy our player hits: the damage goes to the friend's game ("ehp"), its enemy reacts there, and the reaction plays on our copy from its lines. A copy that dies, by our hand or the friend's ("ekill"), stays a copy for its death: the game that runs it sends a dead enemy's lines for 8 s (a lycan's body is taken away after about 2 s), and our copy plays the same death clips (bank 1200), lying down where the real one does; it is given back once they stop. Every death is sent but one the friend's own "ekill" made (a kill within 2 s of applying the friend's damage wasn't: when you both shot the same lycan, the friend's game kept it alive - running and attacking in one game while dead in the other, or standing up again after its death); a dead enemy's lines carry " D", so a copy whose kill never came dies too; a kill that came while this game couldn't look is applied once it can; a re-sync sends the kills again; and a dead copy still shown alive by the friend's lines sends its kill again, and is let go after 10 s. Before (2026-12-01): a copy our player killed died with its AI off, the game's death (its dead action) never started on it, and it stood frozen on its last clip (hip 1.02 m above its feet) while the real one lay down in the friend's game | bot-tested 2026-12-01 in the barn fight: `t_barn_hits.py` 12/12 (B hits and kills one, A kills another: the hit's health and reaction on both within 0.5 s, both deaths' clips on our copy within 0.5 s, both down - hips 0.20/0.21 m above the feet - 0.02-0.04 m apart; A hits and B kills 0.3 s later, B hits and A kills 0.3 s later: dead in the other game 0.15 / 0.17 s after - never before). Not seen in a playtest yet; other enemies' deaths (castle, factory) go the same way but weren't tested |
| Who a lycan goes for | A lycan attacks the player whose game runs it, so who runs it is who it goes for (owner's choice, 2026-12-01: the nearest player, switching sooner, "plus a lycan you shoot turns on you for a few seconds, so you can pull one off your friend"). The nearer player's game takes it when that player is 3 m nearer for 1 s (was 6 m for 1.5 s; the handover glides). A hit hands it to the hitter's game ("eaggro"), which runs it for 6 s, renewed by each hit, nearer friend or not; the other player's hit can take it back once that claim is 2 s old; two claims at once: the host's holds. The hit landed on the hitter's copy with its AI off, so the hitter's game hits it again by 1 from its player once its AI is back: it takes the hitter as its attacker. Only an attack of our player's counts (a shot; the friend's damage, applied here, lands scaled - 31 more than sent - and is set back to the friend's value, not taken as ours); a lycan holding a player in a grab is never handed over (a hit to free the friend left the grab torn apart under them, bots); with both players shooting one lycan every hit now counts in both games (before, a hit within 0.5 s of the friend's was healed back, and for 2 s not sent). Whether it then charges is the game's own: the barn fight's lycans each play a part (I_CallFriends calls the others, WallBreak breaks its wall, the roof ones keep to their roofs) and, given to B's game with B as their target, often kept to it | bot-tested 2026-12-01 in the barn fight: `t_barn_aggro.py` 4/4 in three runs in a row (B's hit: B's game runs it after 0.5 s, A's doesn't take it back though A's player is nearer; A's hit takes it back after 0.5 s; B's player 1.5 m from it, A's 17-21 m: B's game runs it after 1.4 s; one earlier run 1/4, before the test recorded grabs, not explained), `t_barn_both.py` 2/2 (both hits in, in both games; no handover mid-grab), `t_enemy_aggro`, `t_enemy_handover`. Not seen in a playtest yet, nor with free-roaming lycans |

## Not shared yet (to do, roughly in order)

| What | Notes so far |
|---|---|
| Friend's hit reactions | hit clips (600-981) play on the legs layer and are sent as `wlegs` | bot-tested 2026-11-28: a hit on the bot played clip 644 on its own Ethan and on its body in the other game |
| Enemies that move and attack (lycans chasing) | sharing works for spawn/health/death; the copies follow the real ones through a fight (bots, the barn 2026-12-01: no copy over 3 m off for more than 0.2 s, `t_barn_follow.py`); not checked by eye in a playtest yet. The friend's finished spawn points (`coop8_enemies.friend_done`) are never cleared, not even by a load: after a reload a live lycan can be put back in the pool in one game only |
| Bosses (other than Moreau) | Moreau is shared (see above); the others not tested yet: phases, invulnerable forms and vehicle fights may not fit one health number |
| Merchant (Duke), shop, crafting, upgrades | each player's own by design (owner 2026-11-30); your Lei, weapons and upgrades are kept across worlds and loads (`coop8_kit.lua`, see above); supplies can be handed over (Give an item). The shop itself isn't shared |
| Saving / loading in co-op | saving is blocked in test copies; real saves not planned yet |
| Climbing DOWN a ladder (bot only) | `Ladder.DownStartEvent(player)` gets the bot on from the top (real climb-on motion); the input that moves it down isn't found (walk + force always climbs up; stick values don't change it; answering the stick-direction vec2 crashed the copy). A real friend's climb down shows on their body through the pose stream |
| Handcuffed section (castle start) | the bots can't reach it: the scene only forms after the cult house is played for real (its steps are player checks; forcing them leaves the scenes out of order and both games stuck in the truck moment). The owner's castle save (slot 4, 2026-11-29) is just past it (c02_2_Sub_BedRoomHandCuffs 300), so it still needs a real run |
| Castle Dimitrescu (the owner's slot 4: Chapter2_2, the safe room and the Duke, c02_2_Main 500) | 2026-11-30, both bots in the castle (A third person, B first): the in-game suite in B 47 pass, 10 skip, 7 fail - all seven tied to the village save (its doors, gate, barricade, cages, a hard-coded next chapter) or a weapon in hand (`t_fp_live` now skips without one); characters, drops (an herb out on the castle's ground), the kit, give, marker and the Duke pass. A castle door (sm81_078 at -83.9, -11.9, -20.3) opened in B opened in A 0.8 s later, and both shut by themselves 3 s later. Found: the Duke was taken over by the enemy sync (fixed, see above). Not reached in the save: the daughters, Lady Dimitrescu's chase, the moroaicas |
| Third-person-only cutscenes for a first-person player | not possible safely: the third-person world (`DLCRoot_GE/DLC05/.../ChapterTPS`) isn't loaded in a first-person game |

## Bot (test helper, not part of the mod)

The bot walks after the owner with the game's own walking (input answered in its own game, camera turned toward the
owner), jogs when far, teleports when 30 m behind, on another floor or stuck 4 s; can't die; muted.
`dev/bottest/bot_join.py` starts it; `snip/bot_walk.lua` is its brain.

## Platforms (2026-11-28)

| Platform | State |
|---|---|
| Windows | Tested (two copies on one PC). |
| Linux / SteamOS (Proton) | `install-linux.sh` added and tested on a mock Steam library. Not yet run on a real Linux PC or Steam Deck. |
| Installers (v0.4.1) | Windows zip (Install.cmd) and Linux tar with REFramework in `bundled/`; Microsoft's .NET 10 downloaded from Microsoft only when missing (not redistributed: its licence binds the publisher); updates in place (Updating vX -> vY, old coop8 scripts removed, settings kept), no SteamID question. `dev/test_installers.py`: 62 checks on stand-in folders (Linux ones with Git Bash); Microsoft's installer itself is never started by a test. |
| Controller / Steam Deck menu | L3 + R3 opens the co-op menu, D-pad / A / B drive it. Logic tested with injected button flags; no real pad tested. |

## Enemy pool (2026-11-28 17:00)

| What | State |
|---|---|
| Friend's spawn refused because the pool is full | Fixed and bot-tested: a waiting spawn gets a slot when a finished enemy (hidden, or > 30 m away) is put back. Never during scenes. |
| Lycan the friend's game finished stays awake in yours | By design (never removed near a player); it is now put back once hidden or 30 m away if another enemy needs its slot. |
| Lycans gathering under the player during a player walking moment (copy B) | Seen once in the barn; cause not known. |

## Drop-in / drop-out (2026-11-28)

| What | State |
|---|---|
| Host / joiner picked automatically | Bot-tested: right on both sides in 3 runs. |
| Joiner's save never moves the host | Bot-tested: the joiner's story/chapter/door/item events are held while joining. |
| Joiner follows the host's chapter | Since 2026-11-29 by playing on, not by a scripted jump (maps didn't load). A joiner behind or ahead gets a message; one that was ahead and loads a save from the host's chapter goes on with the join (before, it stayed a joiner for good, all it sent held back: bot A, 1.5 h; `t_join_ahead`). A joiner's own body / weapon lines go out during the join (`t_join_allows`). |
| Joiner catches up the story | Bot-tested from a Chapter 1 save to c02_1_Main 1800: main flow caught up, no crash. Re-run with all fixes: Chapter 1 save -> host's c02_1_Main 1800 in about 2.5 min from load, join over 33 s after reaching the chapter, 2 m from the host, no crash. |
| Joiner ends next to the host | Bot-tested (2 m). |
| F9 > Join a friend / Leave co-op | Built; needs two Steam accounts to test. |
| Key items from the friend | Now queued until in play (a key item added while loading crashed a copy). |
| Guest follows the host's objectives | Bot-tested both ways: the guest's own goal change is undone in ~10 s and never reaches the host; the host's new goal shows on the guest in ~5 s. |
| Host / guest for the whole session | Built: roles last through drops under 30 s; enemy ties follow the host. |
| Loading safety | The friend's enemies, key items, story steps (v0.5.3) and the joiner's catch-up wait until the game has been in play 6 s and no chapter change for 10 s (a burst of 10 spawns while loading crashed a copy); the friend's prop states from before an area loaded follow two per look (v0.5.3: the friend's game crashed 0.6 s after 14 came in one frame). Bot-tested 2026-11-30: bot B restarted twice in the barn fight and caught up, no crash. |
| Short drop (game or link frozen 1 min, host moves on) | Bot-tested: the friend catches the missed step and is back beside the host 14 s after returning. |
| Bad connection (150 ms lag, +/- 50 ms jitter, 5 percent loss) | Bot-tested with CoopNet's link simulation (`udpSim` in the config, dev only): short drop back as guest 18 s after returning; long catch-up from a Chapter 1 save over 33 s after reaching the host's chapter, 2 m from the host. Lag can make both games say hello twice: the joiner asks for everything twice (harmless). |
| Long session (90 min, bad connection) | Bot-tested: 8 drops (5 short, 3 long restarts), every join finished as guest beside the host, no mod errors, no crash; game and Lua memory flat (Lua 3 MB). |

## Performance (2026-11-30)

Owner: "can you also make the game more optimized". Measured in bot A (third person, slot 3 in the village, bot B
linked, playing Rose) with `dev/bottest/profile.py`, which now also gives each callback's worst frame and the frames
over 4 ms. The village scene is much busier than the Chapter 1 house of the 2026-11-28 numbers below, and the mod has
grown since.

| | Before | After |
|---|---|---|
| Whole mod, per frame | 4.45 ms | 4.27 ms |
| coop8_gimmicks, per frame | 0.84 ms | 0.45 ms |
| coop8_gimmicks, worst frame | 40 ms (twice a second) | 18 ms (rarely; its looks now 4-6 ms each) |

- The props' look (twice a second) named all 1,173 behaviour trees of the village (7-9 ms) and walked all 260 story
  registers (311 entries) with their targets (8-12 ms), and the crates, cages, slots and pickups came due on the same
  frame. Now a tree, a register entry and an interactable are named once (by address; a gone one drops out with the
  fresh list, all are named again every 30 s, nothing is kept during a load), and the looks take turns on separate
  frames (the slots still before the props' registers, so "useslot" still goes out before a gate's "fsm").
- What is left: the link's files, about 1.7 ms per frame (coopnet_tx.txt written and coopnet_rx.txt read 30 times a
  second, about 1 ms per file operation); only CoopNet and the scripts talking without files would remove it. The
  enemies' id refresh (every 5 s, about 6 ms) and their per-frame safety scan (0.45 ms) are as they were.

## Performance (2026-11-28)

Measured in a bot copy by timing every callback of the shipped scripts (`dev/bottest/profile.py`), Chapter 1:

| | Before | After |
|---|---|---|
| Whole mod, per frame | 2.2 ms | 0.66 ms |
| coop8_ghost (link files) | 1.45 ms | 0.40 ms |
| coop8_enemies (scene scan) | 0.29 ms | 0.025 ms |
| coop8_join (in-play check) | 0.26 ms | 0.013 ms |

- Opening a file costs about 0.7 ms in REFramework (`fs.read` and `io.open` alike), so the link's files are the main cost. coopnet_rx.txt is now read 30 times a second (the friend sends 30), not every frame, and not in a frame that just wrote coopnet_tx.txt. A held-open handle would read in 0.007 ms, but it would block CoopNet's atomic file replace.
- The enemy scene scan (the safety check against destroyed enemies) runs only on frames where something touches an enemy. While the friend moves enemies here, that is still every frame.
- `coop8_in_play()` for the other scripts is cached for 0.2 s (it scans the scene for loading screens).
- The bot copies also run the dev bridge (two file reads, 20 times a second), so a bot copy is slower than a player's game.

## First person (2026-11-29)

Each player can now play in first or third person; the Gold Edition / Winters' Expansion is still needed, because the
friend's body is built from the third-person Ethan's files.

- **The friend's body in a first-person game.** The first-person player (`Character/Ch/ch01/0000`, bank
  `ch01_0000Bank`) has none of the third-person body's animation assets, so `coop8_ghost.lua` loads the motion bank,
  joint map and cloth chain by path (`_GE/Character/Ch/Animation/ch01_1000/...`). The clip lists aren't in memory
  then, so the first stand clip doesn't bind; the body asks again every 0.5 s (bound on the second try in the test).
- **Moves sent from a first-person game.** First person has no upper-body layer: with a weapon, everything plays on
  layer 0 from that weapon's list, and the numbers differ from third person (handgun aim 2100/2200 vs 3200...).
  `coop8_weapons.lua` reads the clip's name and sends the third-person pose slot that every weapon list has
  (Aim_Loop -> 2101 AimIdle, or 2130 AimMove above 0.5 m/s; AimShoot -> 2153; Reload -> 2170; knife Pose_* -> its
  aim). Without a weapon the layer-0 clips are the same numbers except 11, which a table renumbers (catalogues of
  both banks from `dev/bottest/snip/anim_catalog.lua`, matched by clip name; the catalogues are game data, kept
  out of the repo).
- **Bot test (A third person, B first person):**
  - B built the friend's body from the files, with the clip bound and shown at A's position. Screenshot from inside
    its head: the bots stood on the same spot.
  - Every pose slot played on both copies of the body (B's built from the files):
    - handgun: 2100, 2101, 2102, 2130, 2153, 2170, 2200, 2250;
    - knife: 2100, 2101, 2130, 2153.
  - The gun punch (2350) doesn't play in either game, from a first- or third-person sender alike; the arms then
    follow the legs.
  - The clip-name mapping, read from B's real handgun and knife lists, gave the expected slot for all 23 clips
    checked.
  - Chapter sharing works across modes: a chapter jump took both games to Chapter2_2.
- **After the playtest (2026-11-29):** first person plays weapon clips on layers 1 and 2 (not 0); they are read there
  (`t_fp_live`), crouch comes from the game's own flag (`t_crouch_live`), the knife stab / slashes map to third
  person's (owner checked on the bots), and a third-person game sends its body's mesh parts so a first-person game
  draws the hood right (`t_ghost_parts`, screenshots). See `dev/playtest_2026-11-29.md`.
- **Still unchecked:** the gun's position in the friend's hand when they play in first person (sent as an offset from
  the hand joint, which may differ between the two skeletons), and a crouched first-person knife attack (shows as the
  standing one).
- Bot harness: in first person, bot B's walking script opened the pause menu during a story scene (gone with the
  walker off). `rejoin.py` now takes `--fps` / `--tps`, the starter waits for the loading transition to end, and
  `winshot.py` takes screenshots with no extra packages.

## Game menus (2026-11-29, measured in bot B)

Facts for the in-game "Co-op" line (docs/superpowers/plans/2026-11-29-coop-in-game-menus.md, Task 1).

* **Main menu** (`app.GUIMainMenu`): its `selectMenuList` (List of `app.MenuManagerUserData.Unit.Item`, 6 entries)
  drives the `via.gui.ScrollList` (`ItemCount` / `ItemMax` 6). A 7th line: `selectMenuList.Add(<the Options item>)`,
  `ItemMax` 7, `ItemCount` 7, then the game's own `setupScrollList()` writes the texts; line 7's `m_name` Text then
  gets `set_Message("Co-op")`. `set_ItemCount` without `setupScrollList` leaves every line reading "New Game", and
  `setupScrollList` doesn't set `ItemCount` from the list.
* **Deciding:** the game's `updateInput` calls the handler of `selectMenuList[SelectedIndex]` (here `onOption`) for a
  mouse click (selection change and handler in the same frame), Enter or the pad's confirm. A pre-hook on `onOption`
  (void) that sees `SelectedIndex` 6 runs the co-op page and skips the game's Options; other lines run as before. (A
  7th line the list knows nothing about runs no handler at all.)
* **Re-shown:** after a dialog or sub-menu closes, the game runs `setupScrollList` again: line 7 reads "Options" and the
  help line Options' help until they are set again.
* **Help line:** the `GUIGuide` GUI, `/main/c_guide/description/m_text` (via.gui.Text). The game writes a line's own
  help a frame after its cursor moves to another row (`setSelectedIndex` with either flag; `lastIndex` follows at
  once); a cursor that lands on the row it was on leaves whatever text is there.
* **The mouse** (bot B, 2026-11-29, after the owner's report): the cursor follows the pointer only when the mouse
  moves (real moves: after controller input a pointer jump alone selected nothing), and a click takes the cursor's
  row. A click without a move inside a page whose cursor the mod had set took that cursor's line, not the one under
  the pointer (t_coop_reopen TCR2 before the fix); on the game's list right after `setupScrollList` it took the row
  under the pointer (TCR1). The buttons this frame: `via.hid.Mouse` `get_MergedDevice()` `get_Button` /
  `get_ButtonDown` / `get_ButtonUp` (`via.hid.MouseButton` L 1, R 2).
* **Click zones:** `GUIMainMenu.mouseHitController` (`app.GUIMisc.MouseHitController`, `<units>` a List of `Unit`:
  hash, subHash, `HitArea_SelectItem`, the row's Control, handler, canHighlight). `setupScrollList` registers them:
  one `register(key, HitArea, Control, Func, bool, bool)` per row, in the rows' order from the scroll position, the
  key the entry's menu type read directly (not through `getMenuType`), a later row with the same key replacing the
  earlier one. The game runs `setupScrollList` on every cursor move too (`scrollListSelectionChanged` calls it). So
  with the Co-op line (Options' type again) one of the two rows had no zone: hovering still selects it (TCR6), but a
  click there does nothing (TCR1-4, and the owner's "only Enter works"). A zone only makes a row clickable; the click
  takes the hovered row's entry. Fix: a pre-hook on `register` that, inside the main menu's own setup, gives a key
  already used in that setup a key of our own (every row a zone; t_gamemenu_stress 300 cycles: one zone for the Co-op
  row, 7 in all). Zones added by hand with `register` (from the frame callback, then from a pre-hook of the zones'
  `update`) crashed bot B twice (c0000005): the game sets the zones up again on every cursor move.
* **Difficulty choice** (New Game): its own GUI GameObject `GUIDifficulty` (`app.GUIDifficulty`) over the main menu;
  its Back is a right click (Esc and Backspace left it open in bot B; `GUIMainMenu.onCancelDifficulty` alone left it
  drawn).
* **Co-op under Continue:** `selectMenuList.Insert(<Continue's index + 1>, <the Options item>)` (no save: index 0);
  the game's own entries keep their order.
* **The list scrolls** (`via.gui.ScrollList`: `Loop` true, `CursorType` 1): it keeps `SelectedIndex = ScrollIndex +
  CursorIndex`, so `setSelectedIndex(i, false)` alone keeps the cursor's row and scrolls the list (`ScrollIndex` i):
  the entries are drawn rotated, under labels written by row (the owner's game, 2026-11-29: "Options, Options,
  Bonuses, Co-op, New Game, Load Game, Continue"; a click on the row labelled Co-op took Online Store's entry, a page's
  line its neighbour's). `setCursorIndex(i, false)` then `setSelectedIndex(i, false)` puts the cursor on row i with
  `ScrollIndex` 0 (bot B). `setCursorIndex` alone keeps the selection and scrolls the other way.
* **Pause menu** (`app.GUIPauseMenu`): 6 SelectItems (`si_list`, `item1`..`item5`), `ItemCount` / `ItemMax` 5,
  `item5` hidden (one spare line); `MouseSelectType` 0 (main menu: 1). No `selectMenuList`: it reads
  `getMenuData()`. Handlers `onRestart`, `onOption`, `onKeyHelp`, `onRecord`, `onPhotoMode`, `onQuit` (void).
* **Main menu without a save loaded:** the game's player is the menu's own Ethan (`pl9000`, folder `MainMenu`); the
  mod doesn't count that as play (`coop8_menu_player`).

## Sessions and the Co-op line (v0.4, 2026-11-29)

* **Co-op line** in the game's main menu (coop8_gamemenu.lua): shown in the game's own list; the real mouse and keys
  on a bot window: Co-op opens the page, a click or Enter runs a line, Esc goes back (t_gamemenu_input.py 5/5;
  Backspace and the pad's B are read the same way, not tried with keys); the game's own entries stay in place
  (t_gamemenu_stress, 250 cycles).
* **Sessions** (CoopNet.cs CoopSession, coop8_lobby.lua): Steam lobbies for two, Public / Friends only / Invite only.
  On the real Steam with one account (bot A): hosting Invite only and Public, the session data, leaving, Steam's
  public list returning our own lobby through the mod's filters (and not listing it), a bad join failing
  (t_session.py 7/7). The session logic against a fake Steam: 17 tests (dev/cstest), including the host leaving
  (the guest leaves too), other versions never listed or joined, Steam not answering (15 s).
* **Starting together** over the bots' test link: the host's real start sends one "lobbystart" (nothing on the
  press or after backing out); the guest loads its own latest save in its own view mode, a start from before it
  joined is ignored, and one that arrives in play leaves the game alone (t_lobby_host 4/4, t_lobby_guest.py 5/5).
  Overnight 2026-11-29: the guest's load is now the main menu's own "Continue: Yes" handler (onContinueDecide, called
  on its own: no question box). The old StartLoadAuto + requestLoadGameJump(true) put a third person player in first
  person on a black screen (the prologue's save; bot B showed the same with the plain loader, and the menu's own
  Continue came in third person, drawn). A start that arrives while one of the game's screens is open over the main
  menu (Options, the difficulty choice, the first / third person choice, the load screen, a question box, a loading
  screen) waits until it closes, at most 60 s; at the main menu the game's component list reads empty for a frame
  every second or two, which counts as "can't tell" (in play: none in 1200 frames). t_lobby_guest.py 7/7 with Options
  open, 6/6 first person, 5/5 plain, each with a drawn-screen check.
  Review 2026-11-30: a waiting start could run the guest's Continue on top of the player's own start (they answer the
  game's own question box: between it closing and the loading screen, nothing was "open"). Now, once nothing is open
  over the menu, a load running (SaveLoadHelper.IsNowLoad, a scene transition) or the main menu gone means the
  player started on their own: the host's start is dropped without a word (the usual join puts them together). The
  load screen reads its saves while open, so a load counts only once nothing is open. Bonuses (GUIBonusMenuGE, the
  main menu drawn under it, bot A) is waited for too.
* **v0.4.1 menu** (the owner's report: Co-op after backing out opened the difficulty screen): Co-op under Continue,
  every row with its own click zone, the list never left scrolled. A click (and a right click, which goes back) keeps
  the cursor on the row under the still pointer; a key or the pad goes to the page's first line, back to the line a
  page came from, or to the Co-op line. When a page's lines change under the cursor, it stays on its line by label,
  else a note, else the last line (not whatever line took its row: review 2026-11-29). A click within 0.3 s of a page
  change is ignored (a double click's second). Quick join (the first open session found, only from outside a session
  and only while its page shows) and Search sessions (paged). Bot B: t_coop_reopen.py (TCR1-8, real mouse and keys),
  t_gamemenu_input.py 5/5, t_gamemenu_stress 300 cycles (one zone for the Co-op row, unscrolled, no exception),
  t_cursor_keep, t_quick_join, t_session_menu 1-3, t_f9_session, t_review_lobby 1-3. Not tested: a list without a
  save (Co-op first, pages longer than the list: bot B has a save), Quick join between two PCs.
  v0.5.3 (owner 2026-11-30: "they should join in automatically not have to press continue"): a session joined from a
  list line (Search sessions, Quick join, Invites, Join a friend's invite) whose chapter wasn't "-" (the host plays)
  starts the guest's latest save through the menu's own Continue as soon as the session is joined (no save: the new
  game question). t_join_action, t_join_auto.py 3/3 (bot A at the main menu, the session faked: stays at the menu for
  a host at the menu; loads its save and comes in as the joiner for a host who plays).
* **Measured for later (2026-11-29, bot B):** the game's GUI "cancel" is `app.GUIManager.isInputRequested` key
  1883353458 (a right click on the Options screen answered it and closed Options); Esc answered key 343557386 there
  and didn't close it; Backspace answered nothing. The mod still reads Esc / Backspace / the pad's B itself: a pad
  with confirm and cancel swapped (if the game offers that) is not handled, no pad to try it with.
* **Left as they are, with the reason (playtest review minors, 2026-11-29):** M2 a puppet enemy's extra layers (a
  lycan's roar, face) are played while the runner sends them but never faded out when it stops (coop8_enemies.lua
  play_extra_layers): fading needs BlendRate values the game also sets, and checking it needs a lycan in view (the
  bots' saves have none). M12 the lock-in pull fires on any door our own game locks, but only with the friend within
  8 m of it and us 12 m from both, once per 20 s: narrowing it further could bring the barn-house lock-out back.
  M11 ApplySessionLink has no unit test (it calls Steam directly; the two-account playtest covers it).
* **Sync review minors, done overnight 2026-11-29/30 (bots, slot 3, B first person, A third person):** M3 an enemy
  that came out during a scene here no longer drops the friend's later "finished" for the whole session: the mark goes
  once that spawn point isn't out (t_out_in_scene). M6 the friend's scene waiting for our story to catch up counts its
  6 s from the last story step we made, 20 s at most (t_scene_rule +4 cases). M8 the friend's weapon models kept for
  later are forgotten when our player object changes (a load), not found dead by an exception (t_gun_player). M9 one
  door request object per door id for the session, not one per door load (t_door_sp). M11 the hello owed after our
  link restarted goes out once the 10 s between hellos have passed (t_hello_retry: 2 restarts 3 s apart, 2 hellos).
  M13 a knife slash counts as left only for "AttackL" / "Attack_L" as a whole word (t_fp_guard +3 cases). M15 two
  item slots with the same id are logged once (ids unchanged: both games make the same ones). M7 checked, left: no
  material slot is off on third-person Ethan (bot A, Chapter2, all 8 meshes), so the copy the friend parts skip
  changes nothing. The in-game suite (run_tests.py B) gives the door tests slot 3's doors now and skips the enemy
  puppet tests without an enemy set (PA_ID / PL_ID: a fight the friend runs).
* **Pause menu Co-op line (overnight 2026-11-30, coop8_pausemenu.lua, bot B in play):** the pause menu is the
  GameObject "GUIPause"; its rows show its data unit's Items (getMenuData().Items: Restart, Options, Controls, Photo
  Mode, Quit Game, MenuItemID.Hash 518296021 / 2351073725 / 94376261 / 1953507094 / 3184427126), 5 at most
  (ScrollController.maxRow and ScrollList.ItemMax; the list makes ItemMax + 1 row objects; the game's setup sets the
  count to 5 again on every cursor move). A decision goes by the item on that row (Options in twice: row 3 Controls
  still called onKeyHelp), but Restart opens its question box without any GUIPauseMenu method (its item's own state).
  So: Options' item again under Options is the Co-op line (onOption -> the page), maxRow / ItemMax 6 and the count
  set to 6 after each setup (the texts from the items' own localized names). On a page eight more Options items sit
  in front of the game's data (any decision there is onOption, which runs the page's line), known by where they are
  (only Options items, exactly eight, before Restart), taken off when the pages close, when the pause menu closes, at
  its next setup if they were left (a reload, REFramework's "Reset scripts": also re.on_script_reset); the pause
  menu's cancel (isInputRequested 343557386 Esc / pad B, 1883353458 right click) is answered "no" for it and goes back
  a page instead. After a click closes the pages the front items stay 0.3 s more (the game's lines written on them):
  a double click's second click is ignored. Pages (6 lines): Go to my friend, Session (the lobby's lines, "pmenu"),
  Join a friend, Settings (body, messages, supplies), Leave co-op, Back. Measured: the cursor wraps (Up on the first
  line, Down on the last) without scrolling; a click under the last line does nothing.
  Found on the way: on a page, Enter on row 0 opened the game's "Restart from previous save?", and (review) a double
  click on Back opened "Quit the game and return to the main menu?" (No preselected both times; bot B, saving
  blocked) - both fixed as above. Tests: t_pausemenu_input.py 8/8 on bot B (first person) and bot A (third person) (keys, clicks, right click,
  Esc, clicks under the lines, a double click on Back; no question box; the data as it was after every page),
  t_pausemenu_stress 100 rounds, a reload and a "Reset scripts" stand-in with a page open (the data repaired at once),
  Go to my friend from the paused page (moved next to the friend). F9 stays. Not tried: a controller, the DLC's /
  The Mercenaries' pause menus (left alone: the line needs the story's menu, Restart first).
* **Overnight 2026-11-30, the rest:** after a lost script state at the main menu (REFramework's "Reset scripts";
  stood in for on bot B by dropping coop8_gamemenu_data and loading the script again) the next setup put a second
  Co-op entry in and the first showed as another "Options" (the game makes its list afresh only when the main menu
  is entered again). Now the entry is found again by where it is (Options right under Continue and again further
  down) and kept. The friend's body's per-frame posing (aim bend, eyelids) waits while not in play and during a scene
  transition: a "blink error: Invoke threw an exception" line at a load or a main menu jump is gone. A 45-minute soak
  (both bots, a drop every 10 min): no crash, memory flat, both short drops rejoined; the long drop's restart came
  back in Chapter 1 (the bots' only save is now the owner's prologue autosave), and a player behind the friend's
  chapter is told to play on, so that join never "ends" (by design: no chapter jumps). The bot loader's
  requestLoadGameJump argument is false now (true skipped "press F" and left third-person loads black).
* **Not tested yet:** a second Steam account joining a session (Friends only, Public), an invite arriving through
  Steam, the link between two different PCs in a session.
