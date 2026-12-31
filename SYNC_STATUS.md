# village-coop: what is shared between the two games

Kept up to date while testing. "Bot-tested" = checked with two copies of the game on one PC; "owner-tested" = seen
by a person playing. Evidence and details: `coop-anything/games/resident-evil-village/NOTES.md`.

Last update: 2026-12-05 evening, v0.5.9: the fixes from the 2026-12-05 playtest (owner in third person as Chris (coat), the friend in first person) and the friend's video, in the section of that name below. Bot-tested; not yet played by people.

## Shared now

| What | How | Tested |
|---|---|---|
| Friend's body (walk / jog / crouch, position, facing) | `coop8_ghost.lua`, samples ~30/s, 0.15 s behind. Since 2026-12-02 by the game's clock (`coop8_frame_clock`: the frame's start - the game's frame times, via.Application ElapsedSecond, added up and kept to os.clock): the samples carry it, and the body is placed by it before the game's late update, so it moves by what everything else moves by in that frame and is drawn in it. Before, it was placed in re.on_frame - after the frame's drawing is prepared, a moment that wanders 5-20 ms - at os.clock (1 ms steps), and stepped unevenly. Since v0.5.8 it is placed by the draw clock (`coop8_draw_clock`: the game's own time, let fall up to 0.8 s behind os.clock by a stall the game makes up - to 0.78 s; from ~0.8 s the game drops the time and the clock jumps with it; below ~30 fps, where the game can't make time up and drops it every few seconds, it keeps os.clock's pace, taking each frame the time the game loses): by the frame clock, put on os.clock at a stall, the body went ahead by the stall in one frame (0.31-0.44 m at a jog) and then at half the world's speed while the game made the time up. Jogging legs change to walking only once the friend has walked 0.25 s (a turn at a jog dips under the walk line: jog, walk, jog in 0.1 s at every turn) | owner-tested (earlier); bot-tested 2026-12-02 (`t_ghost_smooth.py` TGS3, B jogging to and fro on open ground: the body's speed per frame over the real one, 10th / 90th percentile 0.94 / 1.03, was 0.49 / 1.35; leg flickers 1 in 21 s, was 4-6; v0.5.8 with A stalling about once a second, 70 ms and 0.25 s in turn - `TGS_STALL=1`: jumps 10 -> 0, steady jogging 10th percentile 0.60 -> 0.94, frames outside 0.7-1.4 16.7% -> 0%; with A at 18.5 fps - `TGS_SLOW=30`, a 30 ms spin each frame: jumps 2 -> 0, steady jogging 10th / 90th percentile 0.49 / 1.60 -> 0.92 / 1.09, frames outside 0.7-1.4 70% -> 0.8%; frames drawn from B's own hitches are left out - B's samples carry its frame clock, so A draws B as B's own screen went, still and then fast, while the test's reference, B's game time, runs on: right after a load B's game hitched ~0.7 s as it started jogging, 77 of 564 steady frames outside 0.7-1.4, all but one drawn from it; `--dump DIR` checks a saved run again) |
| Friend's body hidden in cutscenes | ghost hides while any scene runs | bot-tested |
| Story steps (all flows of a chapter) | `coop8_story.lua`: `flow <name> <node>`, follower walks node by node, only once settled after a load (6 s in play); a step this game is already past is dropped, never jumped back to (v0.5.3: playtest 2026-11-30, the owner's c02_1_Main was put back 700 -> 550 and the cellar scene's lycans came out early) | bot-tested, owner + bot 2026-11-27; `t_flow_step`, `t_flow_back` (v0.5.2's script jumped bot B back, this one doesn't) |
| Chapter changes | `chapter <from> <to>`. Since 2026-11-29 no game jumps chapters by script (the scripted change loads the story but not the map: playtest, a grey world); a game behind is told to play on, and follows the friend's story once it gets there itself | bot-tested 2026-11-29 (`t_no_chapter_jump`, `t_chapter_back`, `t_chapter_wait`) |
| Cutscene skip | `skip`: one player skips, the friend's same scene skips | bot-tested |
| Doors (open / ajar / shut, angle) | `coop8_world.lua`: `door ...` | bot-tested, owner + bot (two doors) |
| Story props ("gimmicks": curtain, traps, roller, notes...) | `coop8_gimmicks.lua`: `fsm <prop> <state>` | bot-tested |
| Every saved prop (game's own PropsBehaviorTreeSave list) and every interactable prop: drawers, cabinets, closets, wells, boxes | `fsm`; re-sync `fsmsync` (done states only onto untouched copies) | census: 0 differences left except cutscene actors and crates |
| Props with two trees (closets, drawers, the faucet, kicked barricades: a logic tree that offers the prompt, a motion tree that animates) | `coop8_gimmicks.lua`: the animation as `fsm <prop>`; the logic as `fsm <prop>#L`, sent only after your own press (`InteractNormal.OnSuccessInteract`) or your player held by the prop's own event (the controller that holds you is under that prop: not one standing next to it), once you're free and it's at rest, and not when its event carried you over 1.5 m (a passage: each player's own; measured where the event let you go, not where you ran after); taken only onto a copy untouched or at rest, never into an event (it would play on the other player). A kicked barricade's End also breaks it (colliders, planks, pieces). Re-sync: only the logic state you sent this session (playtest 2026-11-30: the friend still had to open the closet the owner opened) | bot-tested 2026-12-02: drawer shut, opened again and first opened, a barricade kicked by a real button press, and kicked with only the event hold seen (press hook off) (`t_prop_logic.py`, `t_prop_logic_rules`, `t_plank_break`, `t_jack_prop`); a hold-type interaction (`InteractHold`) isn't seen as a press (none in the village to test), its event hold still counts. A prop opened in an earlier game session goes to the friend as its animation only. The friend's state arriving while your own copy is mid-interaction (both of you at one prop at once) is dropped, not applied after |
| Door locks (one-way bolts, key doors): unlocks only | `door ... locked`, re-sync `doorunlock` | 15 locked in each game, 0 different |
| Enemies brought out | `espawn <spawn point>`; a refused request is asked again every 4 s for 2 minutes, and dropped once the friend's game finished that enemy | bot-tested, owner + bot (animals, villagers, goat). Cause of the misses found 2026-11-28: each enemy kind has a fixed pool (8 lycans); lycans the story ends while awake are only put back once the player is far away, so the next wave can be refused until then |
| Enemies / animals finished | `edone <spawn point>` (asleep ones; animals awake too) | bot-tested 2026-11-27 |
| Enemy health and deaths | `ehp` / `ekill` | bot-tested |
| Enemy movement near the friend | snapshot `e ...` lines, the nearer player's game runs it. Never the Duke (em4070, him and his carriage): in the owner's castle save (slot 4) bot A's game took its Duke over from B's (his AI off, moved by the other game) though his shop is each player's own; since 2026-11-30 (after v0.5.0) he is never sent nor taken, and still comes out in both games. Played back, not chased (2026-12-01; owner, watching the bots: "the lycans seem to have a little bit of rubberbanding and then also sometimes their jaw gets stretched back"): each line is kept with its time on the friend's clock, and the copy is put where the lines say the enemy was at the moment the friend's body is drawn (0.15 s behind), blended between the two lines around it, with the clip and layers of that moment; its own clip doesn't move it (MoveController root motion scales 0) and it isn't pushed out of what it overlaps (MoveController adjust off), both given back as they were when it stops being a copy (also when the game takes its body away: pooled lycans come out again on the same objects). It is placed just before drawing, after the game's MoveController and physics: placed at the end of the frame, the next frame's MoveController took the move as one of its character controller, swept it, and drew the copy where the capsule stopped (a roof's edge, a wall the friend's lycan had broken there) or pushed it out. With no player out (a scene parks ours at the origin) copies aren't moved, but still given back when due (a scene starting, the friend's lines stopping); one parked in the pool stays there. The enemies' lines go nearest first, 3000 bytes at most (a snapshot over CoopNet's 6000 is dropped whole). Since 2026-12-02 (after v0.5.6) every snapshot goes as quick parts of at most 1,200 bytes (`R8S2`: the sender's run - new each time its CoopNet starts - the snapshot's id in that run, index, count; a small one is one part), each sent unreliably and put back together by the friend's CoopNet (`SnapJoin`: the newest only, late parts from before a restart dropped); one missing a part is dropped and the next follows 1/12 s later. Before, Village's Steam sent a snapshot over 1,200 bytes the reliable way (legacy P2P), so in a big fight one lost packet held back every snapshot after it. Parts go only to a friend whose CoopNet says every 2 s that it can put them together (`R8K1`); an older CoopNet (v0.5.6 and before) gets each snapshot whole, as before, so CoopNet's version stays 0.80 and players on either version still find and join each other (bots, `t_snap_compat.py`: the v0.5.6 CoopNet on A got all of B's 2,838-byte snapshots whole, none in parts - it counts B's `R8K1` as a bad packet, nothing more - and parts came back on once A had the new one again). Bots (150 ms +/- 10 ms, 5 percent loss, 2,838-byte snapshots, `t_snap_split.py`): stalls over 0.35 s from the link 31 a minute with the old sending, 0 with parts in both runs (10.7 and 11.1 snapshots a second arrive of 12.5 sent; 13 percent lost a part, as 5 percent loss on each of 3 parts gives). The capsule follows by its own sweeps; one held more than 4 m off, or 1.5 m off for 0.4 s, is warped (app.MoveController.warp). Extra layers (a lycan's roars and head on layer 3, its face on layer 5) mirror the runner's: each goes with its frame, blend, joint mask and blend mode (`L<layer>:<bank>:<clip>:<frame>:<blend>:<mask>:<mode>`; a roar is additive - played as an override, the copy's jaw and hips took the roar's own values); one the runner's lines leave out for 0.2 s is let go (blend 0); a clip this game plays on a copy by itself (its AI off) is kept at blend 0; a copy handed back gets its layers let go first. The jaw goes with each line (`J:x:y:z:w`) and is put on the copy: a lycan's jaw isn't its clips' alone (17 degrees off for 15 s on the same clip); a joint lookup that missed (a body not set up yet) is made again a second later, not kept for good. Before, in a barn fight measured where drawn (bot B's copies of A's lycans): 11% of moving frames stepped back, speed 0.0-3.1 times the real one's frame to frame, jumps of 0.5-3.6 m in one frame up to 31 times in 30 s, jaw 21 degrees off; now 0%, 0.83-1.18, none, 0 degrees (median). Before (2026-12-01, owner: after a grab the lycan "would slide some times tposing in the ground"): a copy held a roar on its last frame at full blend for good, or played it with mask 0 (the whole body) instead of the runner's 7 (upper body) - the roar ends crouched, so the hips went to the ground: 45% of the copies' hip readings 0.3 m or more off the real ones' in a barn fight, 0% now. Since v0.5.8 drawn at the friend's body's moment, the draw clock, through stalls and long frames too (by os.clock before the drawing they stepped 0.86-1.19 of the frame's time, up to 21 ms apart from the body; by the frame clock they jumped ahead at a stall; `t_enemy_draw_clock` with stalls 0.99-1.04, the clock only: no fight on the bots; long frames: the draw clock's own test, `t_draw_clock_step`); 20 lines and held poses kept (8 and 6 held a copy still after a stall) | bot-tested (standing lycans; moving fights in the barn 2026-12-01: `t_barn_smooth.py` 5/5 (v0.5.4: 1/5), `t_barn_follow.py` 4/4, `t_barn_unstick.py` 3/3 - a copy put on the roof drawn on its line at once, its capsule warped down; before 6.5 m off for good; the copies' hips against the real ones' and `t_puppet_layers_release`: blend, mask, mode, frame, let go, this game's own roar kept off; `t_puppet_anim` 99% the same clip; `t_enemy_lines`, `t_puppet_root_restore`, `t_puppet_offplay`, `t_enemy_jaw_retry`); the Duke: `t_merchant_own` in both games in the castle (bot A's held Duke handed back at the reload) |
| Going down and getting revived | `coop8_revive.lua`: `down` / `up` / `gameover` | bot-tested once |
| The same pace in first and third person (owner 2026-12-01: "the third person walking speed should be matched to first person") | `coop8_pace.lua`: nothing sent. Both modes walk at the game's same speeds except while aiming: third person's AimSpeedRate is 0.5, first person's 0.9; in a third-person game Ethan's is set to 0.9 (the game's value put back on a scripts reset) | bot-tested 2026-12-01, real keys in bot B: aiming walk 1.29 -> 2.32 m/s (first person 2.22), aiming back 1.17, aiming sideways 2.29; `t_tps_pace` in both modes |
| Catching up after a link restart | `hello` -> every script re-sends its state (`flowsync`, `fsm`, `door`, `espawn`, `edone`) | owner + bot 2026-11-27 (bot caught up 300 -> 700) |
| Co-op menu (F9) | `coop8_menu.lua` | looked at in the bot window |
| Friend's gun in hand (model on their body) | `coop8_weapons.lua`: `wequip`; skeleton and effects borrowed from this game's copy of the same gun | owner's game, screenshot 2026-11-27 |
| Friend's gun sounds (shots, reload, mechanics) at their position | `wsnd <gun> <trigger>` played on this game's copy of that gun's sound container | owner's game: sounds played |
| Friend's muzzle flash and smoke | `wshot`, the gun copy's own effect manager | owner's game, screenshot |
| Friend's arms: gun held / aiming | `wpose <clip> <bank type>`, upper-body layer on the friend's body; it fades in over 0.15 s and out over 0.3 s, since v0.5.8 by the draw clock, through stalls and long frames too (by os.clock in re.on_frame it stepped 0.71-1.48 of the frame's share; `t_upper_fade_even` with a stall in each fade 0.96-1.04; long frames: `t_draw_clock_step`) | owner's game, screenshot |
| Friend's body: aim up/down (spine bend), knife swings, attacks on the legs too | `wpose` / `wlegs` clips with bank type, pitch in the body sample. Since 2026-11-29 the spine bends only while aiming, about the body's own side axis (it tipped sideways before); a first-person stab goes out as the third-person stab (AimAttackC 2152), left / right slashes as 2150 / 2151. Since v0.5.6 (2026-12-01) the clips cross-fade (`changeMotion`'s blend length is a float: given as a Lua integer, 12, it arrived as no blend, and every stand / walk / turn change jumped 20-46 degrees in a frame), and a body action (a drop, a landing) comes in the way the friend's game put it on: `wlegs <clip> <bank type> <blend frames> <curve> <mode>`, from that layer's InterpolationFrame / InterpolationCurve / InterpolationMode (a drop 406: 20 frames, Smooth, FrontFade; a landing 408: 10, Smooth, FrontFade. With 4 frames, linear, the legs flicked into a drop, 13-22 degrees in a frame; crossfading, the drop - a 40-frame loop - went on under the landing and wrapped to its first pose, 12 degrees in a frame. A v0.5.5 game sends no blend: 4 frames); the arms' layer fades in over 0.15 s and out over 0.3 s (`fade_upper`) instead of switching its BlendRate between 0 and 1; a first-person friend's body clips (sent as `wlegs <id> 0 ...`, the weaponless list) play under the arms' weapon bank type, which has the same clips (406, 408, 414, 2790 measured), and switch to bank type 0 only if the clip isn't found there: switching TargetBankType for each restarted both layers (82-88 degree snaps) | owner's game, screenshots; `t_bend.py`, `t_fp_guard`; owner checked the stab and the lean on the bots 2026-11-29; v0.5.6: `walk_legs.py` (B walks t_ghost_smooth's route, A records its body: leg turn in the frames after a clip change, median 42.4 -> 3.4 degrees, 15 degrees or more 24 of 25 changes -> 3 of 29, all vaults 490 and landings 408; with the game's own blend for actions, 0 of 25 and 0 of 39, landings included, no vault on those runs: worst 4.4 and 7.3), `t_jack_smooth.py` with ACTION=fall (a first-person friend dropped 3 m: 5 snaps up to 88.3 degrees -> none; with the game's blend the worst frame is 4.1-7.4 degrees over the actor's own turn in four runs, against 13-22 with 4 frames, and the body's blend into 406 / 408 is the actor's: 20/1/1, 10/1/1) |
| Friend's head looks where they look; friend blinks | Look yaw and pitch from the friend's body in the sample (`lookYaw` was always 0 before); not aiming, only Neck_1 / Head turn (like the game's third person). Eyelids blink between the places read on third-person Ethan's face, every 2-5 s. The head look's and aim bend's joints go with the body they were taken from: in v0.4.2 a load here built the friend's body again but kept turning the old body's joints ("set_LocalRotation" thrown ~120 times a second, head still, until the friend restarted; fixed 2026-11-30) | `t_headlook.py`, `t_blink` (both ways), `t_look_after_load.py` |
| Friend's body's mesh parts (hood, jacket, hand) | `gparts <mesh>:<off parts> ...` from a third-person game; a first-person game used to show every part (the hood through the jacket) | `t_ghost_parts`, screenshots before / after |
| Your character (who the friend sees you as) | `coop8_menu.lua` "Your character" (F9 and the pause menu's Settings): Ethan, Chris (coat, tactical gear, night vision: a "Chris" page), Rose (Shadows of Rose), Heisenberg (`COOP8_LOOKS` in `coop8_ghost.lua`); event `look <key>` when it changes and in the re-sync. The friend's body asks for that character's files and, once loaded, is built again as them: the character's first mesh is the animated root (its own skeleton: its proportions, lifted by its leg length; Ethan's clips drive the joints it shares), its other meshes follow it. Its own chain (hair, Rose's jacket and hood), Moreau's gallery coat chain on Chris's and Heisenberg's coats (their GPU cloth asset can't be set from a script), a coat flare over Chris's holster, the game's three joint-constraint layers (twist, muscle, own: Ethan's body had none), its facial idle clip (blinks; Heisenberg has none). Before (v0.4.4) the meshes copied Ethan's skeleton, and joints sharing his names (Rose's jacket and hair) took his places. A key this version doesn't know is Ethan. A file probe the engine refuses counts as not loaded (and is logged with where it failed): unprotected, it failed every frame and no later pick was ever built (bot B 2026-11-30, after a pick 50 ms after another) | bot-tested 2026-11-30 (`t_look_list`, `t_look_menu`, `t_look_send`, `t_look_recv`, `t_look_rebuild`, `t_look_e2e.py`); every character looked at from four sides in a first- and a third-person game; coat bones swing 16-47 degrees on a turn, eyelids 26-29 degrees |
| Your character's guns | `coop8_weapons.lua`: whoever the friend's character is, it holds the friend's real gun (built with its sounds, muzzle flash and smoke, and its upgrade parts as the friend has them: `wparts <object> <off parts>`) at its hand joint; `wback <mesh> <off parts>`: their first stowed long gun, slung across their body's back as itself. In third person our own gun in hand stays the game's model (our character's body follows our player's joints, so it is in their hand) and our stowed long gun is slung on our back as the friend sees it (owner 2026-11-30: "he is using his weapon kits not the guns I actually have"; v0.4.5 to v0.5.1 drew the character's own weapons of the same kind instead) | bot-tested 2026-11-30 (`t_look_guns`: the LEMI in hand and the M1897 on the back for all six characters; `t_self_guns`, bot A in third person); looked at from bot B: Chris, Rose and Heisenberg hold the LEMI in the right hand |
| Your character's animations | the character's own third-person motion bank when it has the friend's weapon type (Chris: `ch01_2100bank`, his knife and machine gun; Rose: `ch01_6000bank`, her handgun and shotgun), Ethan's otherwise (`use_bank_for`, on each weapon type change); same clip ids and bank types as Ethan's | bot-tested 2026-11-30: Chris's aim (2101) and knife guard (2311) from his own bank; rapid picks soak (18 picks in each game, no errors) |
| Lei and treasures lying around | always each your own (`coop8_items.lua` each_own: app.ItemCategory Money 8, Treasure 12): the friend's pickup neither takes one out of your world nor puts it in your bag | bot-tested 2026-11-30 (`t_kit_rules`: Lei, Crystal Fragment, Pigeon Blood Ruby each your own; ammo, weapons not) |
| Your Lei, weapons and upgrades across worlds | `coop8_kit.lua`: a record (reframework/data/coop8_kit.txt, per inventory) of your Lei, weapons, upgrade levels, attachments and full-upgrade flags, following the inventory in play; put back after a load you chose (SceneTransitionManager.requestLoadGameJump: Continue / Load Game) once in play (Lei set, missing weapons added with createItemCore + Inventory.addItem, levels and attachments set, makeCustomParameter + applyCustomizeParameter); a New Game (requestNewGameJump) starts a record of its own. Since 2026-12-27 each playthrough has its own (`coop8_kit.txt`, `coop8_kit_run<n>.txt`; `coop8_kit_runs.txt` says which save slot, by its time stamp, is of which): before, a New Game and then an older playthrough's save gave that save the new game's Lei and weapons. A save the list doesn't know keeps its own (`dev/kit_runs_test.py`, the real scripts with a made-up game; in the real game 2026-12-27, `dev/bottest/t_kit_runs.py`: v0.7.0 gave a 491 Lei save the new game's 77777, now 15/15 with Continue - the game has put its pick, not -1, in slotIndex by the time a save is applied - and a Restart); other loads (a retry) keep the game's values | bot-tested 2026-11-30 (`t_kit_load.py`: after A loaded a save with 380 Lei, LEMI level 0 and no GM 79, it had the recorded 880 Lei, level 1 and the GM 79). A real game over and Restart keeps the save's Lei (2026-12-27). Not tried: attachments |
| The story's item boxes (each game's own) | Village has no item box a player opens. app.ItemBoxManager holds 4 boxes (app.ItemBoxName Box0-3) that the story uses when it takes your things away for a while: InventoryManager.moveTo(box) copies the bag's items and Lei into the box (the items leave the bag a moment later), moveFrom(box) gives them back; app.InventoryItemBoxMap pairs each inventory with its box (Ethan's -> Box0, Chapter2_1 -> Box1, Chapter2_3 -> Box2, Chapter3_2 -> Box3). Each game does that with its own story, so nothing is sent; but the key items watcher read it as every key item "used up" (the friend's game took them out of its bag) and the weapons record (coop8_kit.lua) followed the emptied bag. Now a key item gone into our inventory's box is noted and not sent, nor is its coming back; the record waits while every recorded weapon is gone from the bag and one is in the box (and a load we chose waits to put it back). moveFrom called from a script crashed bot B: the mod never calls either | bot-tested 2026-11-30 (`t_story_box.py`: B's own bag into its box with the game's moveTo; before the fix A lost its 3 key items and B's record its 3 weapons; after: both kept, the stand-in load waited, the stand-in give-back sent nothing; `t_kit_rules`). Not tried: the story's own strip in a real chapter |
| Give an item | `coop8_items.lua` coop8_items_give, the co-op menu's "Give an item" page (pause menu and F9): our supplies that a drop may carry (ammo, healing items, crafting materials; not treasures), one / half / all; taken out on the game's update (`Inventory.reduceItem(id, n, false, false)`: up to n, a whole stack goes) and only what left is sent as `idrop <token> <item> <n> <x> <y> <z> give`: the friend's game puts it in its bag (a v0.4.5 game does too: a drop from "another chapter"), a full bag sends it back (`idropok <token> back`); not while the friend isn't linked | bot-tested 2026-11-30 (`t_give_rules`, `t_give_menu`, `t_give_e2e.py`: 5 bullets B -> A; A's bag full: B's 2 herbs came back) |
| Friend marker and health | `coop8_marker.lua` (owner: smaller, in the game's style, and "stationary above the friends head"): a small chevron over the friend's head from 10 m, only while they're on the screen (nothing at its edges), at a steady height (their head's, eased), tinted by health (off-white, amber under 60 percent, red under 30), the distance over it; the name (the session's other player, the direct-link Steam friend from CoopNet's `peerName=`, their character, or "Your friend") and a hairline of health while you look their way; red "DOWN" while down. Hidden in cutscenes, loading, F9, and on every game screen that holds the GUI manager's exclusive list (`exclusiveArrayLastIndex` > 0: the typewriter's save screen read 1, play 0), the pause menu, the inventory, the shop, the map; setting When far / Always / Off. Health: `coop8_revive.lua` sends `hp <share>` quietly on a 2 percent change (whole percents, looked at every 0.5 s), every 10 s and in the re-sync | bot-tested 2026-11-30 (`t_marker` in both games: ahead, behind and off the screen (none), beside, Always, down, tints, names; `t_hp_e2e.py` 3/3; screenshots of bot B: the edge arrow (before the owner's last change) and the name, hairline, "23 m" and chevron over the friend) |
| Friend on the game's map | `coop8_marker.lua` map_place: the map screen (app.GUIMap) keeps our icon (playerIconPanel) where we are on its 1920 x 1080 layout and pans and zooms the map under it; its coordinates are the world's (x, z) x the map data's areaMapBaseScale (3.2: movePosition is -3.2 x our position when centred on us, measured indoors and out), shown x worldMoveScale (the zoom); +x right, +z down. The friend's dot (with a notch the way they face, and their name) goes that far from our icon; off the map's frame, an arrow at its edge | bot-tested 2026-11-30 (`t_marker` M8 with a stood-in map; bot B's map with bot A in the house 20 m off: the dot on that house, screenshot) |
| A Restart keeps the game's values | `coop8_kit.lua`: GUIPauseMenu.onRestartDecide / GUIGameOver.onRestart (and the DLC's) mark the next load within 30 s as the game's retry: the record follows the game's values (Lei back to the checkpoint, as in the game) instead of being put back | `t_kit_rules` (the decision). Not tried: a real death's retry (a bot can't be killed by a script: the manual hit didn't take) |
| Your character in your own third-person view | `coop8_ghost.lua` update_self: the character's meshes on our player's own joints (SameJointsConstraint: the game's animation, IK and our gun fit), its chains and face, our player's third-person Ethan meshes off (on again for Ethan, first person, cutscenes); its head parts (face, eyes, hair, head gear) hidden while the camera is within 0.45 m of the head joint (first-person moments of a third-person game, v0.5.3) | bot-tested 2026-11-30 (`t_look_self`, `t_self_head`: Chris (tactical gear) with eyes, 3 head parts hidden at the head and drawn again; bot A in third person) |
| Characters' hair colour | `coop8_ghost.lua` tint_hair, `COOP8_LOOKS` hair: Rose's and Heisenberg's hair materials have no colour of their own (BaseColor 1, 1, 1; Ethan's carries 0.53/0.40/0.30, Chris's 0.6 grey): the game colours them where it builds them, and built from the files they drew pale, white-blond strands (owner 2026-11-30: "roses hair is messed up for her model"). Their hair materials (not Rose's cap) get dirty blonde (0.70, 0.53, 0.36) and dark brown (0.30, 0.22, 0.16) once loaded, on the friend's body and on our own. Rose's hair texture is faint: at her material's own cut-off (DissolveThreshold 0.45) most of each strand was cut away and her hair drew as a thin see-through net (owner 2026-12-01: "roses hair is still messed up"); her hair materials get 0.15 (Ethan's are 0.41-0.45, Heisenberg's 0.30; ray tracing, the dither range and the mesh's flags changed nothing) | bot-tested 2026-11-30 (`t_look_hair`, `t_look_self`); looked at from bot B before and after; Rose's cut-off 2026-12-02 (`t_look_hair`, screenshots front and back; no Rose of the game's own to compare) |
| Friend's gun when this game doesn't own that gun | `wres`: model, skeleton, effects and sound container built from the friend's resource paths | bot test (forced paths) |
| Interactions seen on the friend's body: doors (reach gesture), pickups, drawers, ladders, and the moves where an event takes the body over (crawling under barbed wire, closets, shelves; full pose incl. fingers, blended since 2026-12-01) | interactables: `InteractNormal`, `InteractDrawer`, `InteractHold`, `InteractRelease`, `InteractItemGet`, `InteractFile`, `InteractInsight` (snapshot counts `InteractedStartNum/EndNum`). An event move: `wjack <name@x,y,z> <bank> <clip> <clip list path>` (the friend's body borrows the clip: since v0.5.6 the list is loaded by that path - `_GE/...`, as the friend's game resolved it - into a DynamicMotionBank under bank 902 and played from there; before, from v0.2 on, it was handed over the wrong way, never loaded, and the body stood still under the pose) and, while the friend's layer 0 is Jacked, the pose stream (55 joints, with each snapshot: about 12 a second). Since v0.5.6 (owner 2026-12-01: "only certain animations were choppy or jittery like when he goes under the barbwire and when he opens the closet doors") the pose goes packed (`posec`: 7 characters a rotation, 12 bits for each of its three smallest parts, within 0.06 degrees), so a snapshot in an event is ~435 bytes instead of ~1,670: over 1,196 bytes CoopNet sends it the reliable way over Steam (legacy P2P's 1,200-byte limit for unreliable packets), and one lost packet holds back every later one - a freeze, then a jump (two games on one PC never lose one, so the bots never showed it; since 2026-12-02 snapshots go in quick parts to a friend whose CoopNet can put them together, and the bots' link simulation sends a packet over 1,200 bytes the reliable way, as Steam does). The pose runs on 0.6 s after the move (the body takes 0.5 s to settle); the receiver keeps it by the friend's clock, blends it in and out over 0.2 s (the body's own rotations turned toward it) instead of switching it on and off, in a gap carries it on the way it was going, slowing to a stop over 0.1 s, then eases to the borrowed clip, and when poses come again catches up over 0.15 s instead of jumping. Known limit: a first-person friend's pose isn't the clip's - their game turns the body and arms for its camera, 30-60 degrees at the hips and hands, changing as the move goes - so in a gap over 0.1 s their body eases toward a pose up to that far off, and back (tried: carrying the clip on with the offset at the gap's start drifted further, up to 72 degrees; holding still is worse). Since 2026-12-21 (after v0.5.19, not released; owner: "make sure third person animations are always played on the friends body even if they are playing in first person") a first-person game sends no pose in a move at all (`coop8_ghost_pose_send`), so the friend's game plays the move's own clip - the third-person one, the only one there is - and the limit above is gone for them. Bots, the shelf, A in first person acting: with its stream the copy was within 1.8 degrees of A's own camera-turned body; without it the copy is the clip's pose (85 degrees and 0.28 m at the hip from A's own body, as meant), its clip within 1.0-3.5 frames of A's at the drawn moment, worst one-frame joint step 12.8-14.4 degrees (19.7 with the stream), snapshots 22 bytes. A third-person game keeps its stream: without it (test switch `coop8_pose_test = "off"`) its copy was 12.5 degrees (median, p95 55) from its own body, which is not the bare clip. Since v0.5.8 the pose is put on at the draw clock's moment, as the body is placed, through stalls and long frames too (by os.clock just before the drawing it stepped 0.85-1.15 of the frame's time; `t_pose_even` with stalls 0.99-1.04; long frames: `t_draw_clock_step`); 20 poses kept (6 held it still after a stall) | v0.5.6: `t_jack_smooth.py` (sm83_219_Shelf_00_MoveBreak in the village square, the actor's body as its own game draws it against the other game's copy at the same moment; 9 checks, among them the borrowed clip playing - bank 902, frames moving - and the snapshots' size, 434-436 bytes): worst one-frame joint jump over the actor's own 87.6 before -> 5.9 and 14.9 degrees with A (first person) acting (the second at the bots' ~75 fps), 9.6-10.2 with B (third person), 2.8-4.0 with B after a load; median of the worst joint's angle to the actor's 1.4-2.0. With the snapshots held back 0.3 s of every second (STALL=0.3/1.0) and B acting: p95 19.8-22.4 degrees, worst jump 5.3; 7% held back (0.07/0.5), A acting: p95 21.5-26.4; A acting with 0.3/1.0: p95 36-83, the known limit. `t_list_cold.py` (a game that hasn't used the event loads the list in ~3.2 s and draws nothing from it before); `t_gesture_smooth.py` (the reach gesture 3160 on doors, drawers, closets and pickups, with the arms layer off as with no gun in hand: worst 11-12 degrees in a frame at the bots' ~120 fps, 6-9 per 1/120 s at 73-76 fps; the instant switch v0.5.5 made, forced in the same run: 86-89, 25-34 per 1/120 s) |
| On-screen goal (objective) | `coop8_goals.lua`, event `goals <seq> <keys>` when the set shown changes; the other game takes away goals the friend doesn't have (`ObjectiveManager.unregisterObjective`) and adds the friend's through their `app.Objective.addObjective()`. Old messages ignored by seq | bot test 2026-11-27: added and removed in one game, mirrored in the other, no bounce |
| Items lying in the world (`app.Spawn.ItemSpawnInfo` in `*_ItemSet_*` folders) | `coop8_items.lua`, event `ipick <placement> <item> <count>`; re-sync sends every completed placement. Key items (app.ItemCategory KeyItem: keys, crests, the chain cutter) go to both inventories, unless already owned (InventoryManager histories); weapons, maps, upgrade parts, recipes and hints stay in each world for each player (v0.5.3: a weapon put in the bag by script froze one pick-up and came before both crashes of the playtest), nothing is handled while a scene runs here. Supplies: F9 "Supplies" = One shared world (default: picked up once, gone for both) or Each your own | bot test 2026-11-27: bot picked a herb, gone in the owner's game; bot's key item added to the owner's inventory |
| Key items handed over by the story or used up on a lock / puzzle | `coop8_items.lua`: the KeyItem part of the inventory compared every 1 s in play; `ikey + <id> <n>` (friend adds it unless held or ever held), `ikey - <id>` (friend's copy taken out); re-sync sends every key item held | bot-tested 2026-11-27 night: use-up, gain and re-sync each mirrored in the other copy, no bounce |
| Discarded items go to the friend (Discard to give) | `coop8_items.lua`: Village lets only ammo be discarded (item data: `BasicSpec.CanDiscard` true for the Bullet items only). The real Discard (context menu > Discard > "Discard item?" Yes) runs none of the `GUIInventory` discard methods a hook could see, nor `Inventory.removeItem`; at the Yes the entry is marked `isReserveOnRemove` / `IsHidden` and it goes when the inventory closes. So while the inventory shows (`GUIManager.isShowingGUIInventory`, 5 looks a second): the discardable items' totals at opening and each entry marked; once closed, an item's discard is what was marked, at most what left the bag. Event `idrop <token> <item> <count> <x> <y> <z> <chapter>` (only while the friend is linked); answers `idropok <token> got` at once, then `ground`, `bag` or `back`. The friend's game puts it on its ground at our spot with the game's enemy-drop call (`ItemSpawnInfoHolder.RequestEnemyDrop`) when the chapter is the same, the spot is within 30 m, one area's drop pool is loaded with an unused one and fewer than 3 of ours lie there; a drop not out in 3 s is taken back on its slot (`IsRequestEnemyDropCancel`, `cancelRequestOption`, `ResetRequestEnemyDropCancel`) and goes to the bag; the bag is `createAndAddItem` on the game's update (like key items) when `Inventory.canAddItem` says it fits. A full bag or a non-supply comes back to us; a drop never acknowledged comes back after 90 s of the friend being there; an acknowledged one never by itself. A joining game sends and answers drops (and its character) too (`coop8_join.lua` ALLOW). Enemy-drop slots (`ItemSpawnInfo_EmDrop_NN`, in ItemSet folders) are left out of `ipick` now: the same slot name holds different drops in the two games | bot-tested 2026-11-30: `t_drop_rules`, `t_drop_recv` (ground / bag / far / other chapter / key item / repeat / full bag), `t_drop_send`, `t_drop_back`, `t_drop_cancel`, `t_join_allows`, `t_drop_e2e.py`, and `t_discard_ui.py` with the real inventory and real keys (30 bullets discarded in B were in A's bag); reviewed (the review's give-back and join findings fixed). The village start's drop pool has no ammo, so there ammo goes to the bag |
| Following the friend between chapters | by playing on only (see Chapter changes); forward only | bot-tested 2026-11-29 |
| Cutscenes the friend starts | `coop8_story.lua`: a scene is sent only once it runs and can be skipped (v0.5.3: a book stays the player's own; since 2026-12-21 Rose is the host's alone to carry, and the crib scene is the host's, replayed for guests: see "The opening with Rose"); replays the friend's scene here: never one this game has played; since 2026-11-29 always (no distance limit), the player pulled to the friend and this game's story caught up first, never into another chapter's scene; skipped after 120 s if still running | `t_scene_rule` (the decision; not walked through again) |
| Breakable crates | `coop8_gimmicks.lua`, event `crate <name@x,y,z>` when the LIVE crate's tree goes to "Broken" (crates are pool objects: a stale copy can stand on the same spot); the other game breaks its live crate the knife's way (`PhysicsRigidbody.startBreak`: pieces, drop, spot finished), now or once it is live; re-sync sends every crate broken this session. The drop is an item placement, shared by `coop8_items.lua` | bot-tested 2026-11-29 (`t_crate_live`: send, receive, what's drawn; spot stays finished after leaving and coming back) |
| Hanging item cages (`sm83_207` at `PropsSpawnInfo_ItemBoxHangingCage_<n>` spots) | `coop8_gimmicks.lua`, event `cage <chapter>/<folder>/<spot>` (the chapter folder from the spot's folder path, then the folder's name and the spot's name: the same in first and third person, and kept apart from a later chapter's copy of the village, which can reuse the names) when a cage spot's `PastSpawnItem` turns true between two looks in play (its cage fell, broke and dropped its supply). The other game notes it, and once its cage hangs there, it is in play and settled after a load, hits it with the game's manual damage (`PropsDamageController.addManualDamage` from its player): the cage falls, breaks and drops the same way, 40 m away too; again every 5 s until it is broken, for up to 30 min (a re-sync starts the wait again). More hits while a cage falls change nothing (measured). Nothing is sent back while the friend's break is on its way. `PhysicsRigidbody.startBreak` (the crates' way) shattered a cage in the air and, 40 m away, left it half-broken (no supply, spot not done). Re-sync sends every cage broken this session. The supply is an item placement, shared by `coop8_items.lua`. Not sent: a cage broken in the half second before a chapter change's transition | bot-tested 2026-11-30 (`t_cage_send`, `t_cage_recv`, `t_cage_pending`, `t_cage_resync`; live: a cage broken in bot A came down in bot B's game 1 s later, and again when B reloaded its save); reviewed. Not tried: a real gunshot or explosive (the bots can't aim up), a later chapter's village |
| Key items placed in puzzles (the village gate's crests) | `useslot <gate@x,y,z/slot>`: an item-use slot (`app.ItemUseCheckParam` under a set model) reached Success, the other game runs RemoveItem -> Success; `prog <gate@x,y,z/picture> <n>`: the crest picture's progress. With every slot placed the gate opens by its own flow (colliders switched). Forward only; re-sync | `t_useslot`, `t_pe_noback`, walk test through the gate; owner walked both bots through 2026-11-29 |
| Catching up after one game loads a save | that game says hello once settled, the friend answers with its whole state (forward only) | bot B reloaded an older save: the gate the friend had opened opened again by itself |
| Boss fight: Moreau (Chapter2_4) | same as enemies: `ehp` health, `ekill` death, AI run by one game (host on ties) | bot-tested 2026-11-28: damage from either game matched in both (22400, 19400), a kill in one killed it in both, same story steps and death scene in both |
| What the friend carries (the baby at the start of the game) | `coop8_carry.lua`: `wcarry ...` with the carried object's meshes, joint, bank and clip; built on the friend's body (face animated with the body's bank); poses re-sent on re-sync; since 2026-12-21 only the host carries Rose (guests' arms stay empty, their own Rose hidden) | bot-tested 2026-11-28, screenshots of both games; `t_rose_host_only.py`, `t_carry_host_only` |
| Going down (revive) | `coop8_revive.lua`: the downed player falls (clip 800) and sits on the ground (clip 305 held on frame 3, like Molded Together's sitting pose in RE7), in their own game and on their body in the friend's game; standing again on `up`. v0.5.3: a lycan's kill grab is an event action on our player (app.EventActionController, owner ch1300g54_00_EventPlayerWork) that never ends once its game over is refused; the action active when we go down is ended with EventActionController.endForceActiveTask() when we get up (owner 2026-11-30: "It didn't actually bring me up"). v0.5.4: a game whose player is gone while down (a load) sends `up`; a friend's down with no `up` / `gameover` for 100 s is dropped every frame and before our own fatal hit (it was checked only when we went down, which a friend's down prevents: bot B kept bot A down 10 min after A loaded a save, A's body sitting, B's revive off) | bot-tested 2026-11-28 with screenshots; 2026-11-30 `t_revive_grab.py` in the barn fight (third person: grabbed down by the lycans, up, the action ended, walking again 0.94 m; before the fix 0.00 m on clip 0); 2026-12-01 `t_revive_lost_up` (fails on the old behaviour: no `up` sent, a 105 s old down held) |
| Lycan grabs, seen by the other player | The grabbed player's body: the pose stream, as on ladders (their main joints, 15 times a second, while the grab's controller ch01_0000_ch1301gNN_00_A drives their layer 0). The lycan: while an event drives its layer 0 (a grab: Jacked, on the grab's own bank 0 clip 0, which the other game can't play: the grab's list is loaded only where it runs, and its own bank 0 clip 0 is another clip) the game that runs it sends its pose (`epc <id>` lines since v0.5.6: offset and hip positions, 25 joints' rotations at 7 characters each, ~270 bytes against 738 written out as `ep`, which a v0.5.5 game sends and is still read; at most 2 a snapshot, the nearest its player: with the grabbed body's packed pose and the lycans' "e" lines, nearest first, a grab's snapshot fits one unreliable Steam packet unless a big fight's "e" lines fill it), and the other game puts it on its copy just before drawing (after a scan of its own that frame, not while loading) and leaves the copy's own clips alone; its copy follows it to the grab (the stuck-copy warp above). Both poses are blended (owner 2026-12-01: "the animations for the other person being grabbed appear jittery"): kept with the friend's clock and put on as they were at the moment the friend's body is drawn (0.15 s behind, like its place), between the two around it, instead of stepping 15 times a second. After the grab, the lycan knocked back plays its own clips again, with its roar layer mirrored (see the row above: it used to slide on, frozen and sunk into the ground) | bot-tested 2026-12-01 in the barn fight, A grabbed by g40, g46, g52, g65: `t_grab_view.py` 4/4 (compared at the moment B draws: B's copy of A's body within 2 degrees of A's, median of the worst joint; the lycan's copy within 3 degrees and 0.03-0.59 m of A's lycan; before: the copy on its roof 11-12 m away, 87 degrees off), `t_ghost_pose_smooth` and `t_puppet_pose` (a pose stepping 15 times a second shows in between in 68-74% of frames; before 0%), `t_pose_interp`, `t_enemy_pose_fmt` (v0.5.6: the packed line out and back, rotations within 0.043 degrees, 269 characters), `t_enemy_unstick`; `t_grab_view.py` now also prints the snapshot sizes while grabbed, but wasn't run again with `epc` (the bots' newest save is no longer the barn fight, 2026-12-01 night). Not seen in a playtest yet; other enemies' grabs (castle, factory) go the same way but weren't tested |
| Enemy hits and deaths, seen by the other player | A copy our player hits: the damage goes to the friend's game ("ehp"), its enemy reacts there, and the reaction plays on our copy from its lines. A copy that dies, by our hand or the friend's ("ekill"), stays a copy for its death: the game that runs it sends a dead enemy's lines for 8 s (a lycan's body is taken away after about 2 s), and our copy plays the same death clips (bank 1200), lying down where the real one does; it is given back once they stop. Every death is sent but one the friend's own "ekill" made (a kill within 2 s of applying the friend's damage wasn't: when you both shot the same lycan, the friend's game kept it alive - running and attacking in one game while dead in the other, or standing up again after its death); a dead enemy's lines carry " D", so a copy whose kill never came dies too; a kill that came while this game couldn't look is applied once it can; a re-sync sends the kills again; and a dead copy still shown alive by the friend's lines sends its kill again, and is let go after 10 s. Before (2026-12-01): a copy our player killed died with its AI off, the game's death (its dead action) never started on it, and it stood frozen on its last clip (hip 1.02 m above its feet) while the real one lay down in the friend's game | bot-tested 2026-12-01 in the barn fight: `t_barn_hits.py` 12/12 (B hits and kills one, A kills another: the hit's health and reaction on both within 0.5 s, both deaths' clips on our copy within 0.5 s, both down - hips 0.20/0.21 m above the feet - 0.02-0.04 m apart; A hits and B kills 0.3 s later, B hits and A kills 0.3 s later: dead in the other game 0.15 / 0.17 s after - never before). Not seen in a playtest yet; other enemies' deaths (castle, factory) go the same way but weren't tested |
| Who a lycan goes for | A lycan attacks the player whose game runs it, so who runs it is who it goes for (owner's choice, 2026-12-01: the nearest player, switching sooner, "plus a lycan you shoot turns on you for a few seconds, so you can pull one off your friend"). The nearer player's game takes it when that player is 3 m nearer for 1 s (was 6 m for 1.5 s; the handover glides). A hit hands it to the hitter's game ("eaggro"), which runs it for 6 s, renewed by each hit, nearer friend or not; the other player's hit can take it back once that claim is 2 s old; two claims at once: the host's holds. The hit landed on the hitter's copy with its AI off, so the hitter's game hits it again by 1 from its player once its AI is back: it takes the hitter as its attacker. Only an attack of our player's counts (a shot; the friend's damage, applied here, lands scaled - 31 more than sent - and is set back to the friend's value, not taken as ours); a lycan holding a player in a grab is never handed over (a hit to free the friend left the grab torn apart under them, bots); with both players shooting one lycan every hit now counts in both games (before, a hit within 0.5 s of the friend's was healed back, and for 2 s not sent). Whether it then charges is the game's own: the barn fight's lycans each play a part (I_CallFriends calls the others, WallBreak breaks its wall, the roof ones keep to their roofs) and, given to B's game with B as their target, often kept to it | bot-tested 2026-12-01 in the barn fight: `t_barn_aggro.py` 4/4 in three runs in a row (B's hit: B's game runs it after 0.5 s, A's doesn't take it back though A's player is nearer; A's hit takes it back after 0.5 s; B's player 1.5 m from it, A's 17-21 m: B's game runs it after 1.4 s; one earlier run 1/4, before the test recorded grabs, not explained), `t_barn_both.py` 2/2 (both hits in, in both games; no handover mid-grab), `t_enemy_aggro`, `t_enemy_handover`. Not seen in a playtest yet, nor with free-roaming lycans |
| World check: what the event sync missed | `coop8_check.lua`: every 5 s each game lists its saved objects (the save markers, the stored records, and loaded doors, props, item and crate spots no marker lists), hashes them in 64 buckets and sends the sums (`wsum`); differing buckets are narrowed to records (`wkeys`, `wrec`). Per field: progress wins (broken, solved, taken, unlocked, done), the host for back-and-forth states (a door's fixed state), a done-looking prop state over an untouched one, the host's value for a guest's record still as it was when it joined (`~pre=1`); enemy and zone records and unknown kinds are only reported. A loaded object is fixed through its driver's own line (`wfix` -> `wapply` door / fsm / crate / ipick, the guards checked again when it lands), an unloaded one by writing its stored record; props and items are fixed only once a driver says they are shared (each player's own items, passages, muted props and cutscene actors never: `wskip`; nobody can say yet: `wlater`, asked again later). Only while linked, never while joining. Fixes wait while either player is within 4 m, an event or cutscene runs, a load or menu is up, the stories or chapters differ, or within 10 s of either game's own change; 4 a second at most; a record fixed 3 times a minute, or a fix that changes nothing, is left and reported. F9: World check Fix / Report only / Off; the Session page shows "World check: in step" / "n fixed, m waiting"; `[coop8_check]` log lines (`differs`, `fixed`, `left`, a `summary` each minute) | bot-tested 2026-12-07: `t_check_rules` (26 rule and guard cases), `t_check_exchange.py` (2 diffs found in 2 s, cleared in 4 s), `t_check_fix_loaded.py` (crate, door, supply fixed in B through A's drivers in 17 s; untouched prop logics left out), `t_check_fix_stored.py` (a door B hasn't loaded: its record fixed, and it loads open), `t_check_guards.py` (waits while B stands at the door, fixed 1-5 s after B leaves), `t_check_menu` (the setting), `t_check_census`, `t_check_review.py` (14 cases from the final review: the skip list on stored and unclaimed records, a whole crate, pooled addresses, the winner busy, `wapply` guards, the pre-join snapshot both sides, no census while joining or unlinked, a failed read never written); `t_check_soak.py` 10 min, both bots round the village: no fights, no errors, census reading frames ~0.22 ms, scene-search frames ~1.7 ms (~8 a census of ~8 s), worst 5 ms, traffic ~15 KB/min a bot while moving, ~0 standing still |

## The host's world for the guest (2026-12-15, v0.5.10)
`coop8_hostworld.lua`; design: `docs/superpowers/specs/2026-12-15-host-world-design.md`.
- **Way there:** guest "worldask <stamp> <format>" (again every 5 s); the host answers "worldno <stamp> <why>" or takes its world
  with the game's own `SaveMarkerHolder.PrepareSave` (3 ms), writes it as text a few ms a frame and hands it to CoopNet
  (`coopnet_world_out.txt`), whose world lane (R8W2 / R8X2 packets, deflated, friend 1 only) brings it to `coopnet_world_in.txt`.
- **In:** the guest's next load (Continue, or "latest" in play) has its records changed for the host's in a pre-hook on
  `SaveLoadManager.PreApplySaveData`; kept: bag, box, Lei, files, records, health, weapons. Then the join starts again
  (`coop8_join_after_world`).
- **Saving off there:** `SaveLoadManager.SaveViaStart` is skipped for game slots (the system save goes on), except for the guest's co-op save (next part).
  On until an own save is loaded, a new game or the main menu; kept over a reset of the scripts (`coop8_hostworld.txt`).
- **Restart / a real death** there: the newest copy again (asked for when the guest goes down, and every 5 minutes). With the
  host gone, the guest is told so, and its own game copies the world every 5 minutes instead.
- **Home again:** `coop8_kit.lua` doesn't follow Lei and weapons while there: the own save's come back as they were.
- **Refused:** a host in the DLC or The Mercenaries, in a scene, loading, or itself a guest; a world with a record missing.
- **Tests:** `t_hostworld_rules`, `_copy`, `_join` (in the suite); two bots: `t_hostworld_play.py` (25 checks; host in the village
  and the castle), `t_hostworld_menu.py` (16, both views), `t_hostworld_link.py` (10% loss: 2.2 s; a dead link). C#: `world_*`.
  The bots' own save guard also skips `SaveViaStart`: the saving tests go by this block's count (`W.blocked`), not only the files.
- After landing the world check still finds a pair of doors near the host moved by the join's story catch-up, and puts them back
  within seconds; 50 untouched props' records in areas only the host had visited (all values 0).

- **Every chapter the game can start** (bots, 2026-12-15, v0.5.11): `t_hostworld_chapters.py` starts the host in Chapter 1,
  2_3 to 2_7, 3_1 (Chris) or 3_2, or the castle save; the guest comes from its own village save. First person: all nine. Third
  person: Chapter 1, 2_3, 2_5, 2_6, 3_1. Each time: the host's place, character, story steps and every record; the guest's own
  save, Lei and things back at home; the save files unchanged. These are each chapter's first minutes, not a game played there.
  Whose bag: in Chapter 1 and as Chris the guest gets a copy of the host's (the game gives those characters a bag of their own);
  elsewhere the guest keeps its own. 2_8 and 3_3 can't be started that way.
- **Found by it, in v0.5.10 too:** Chapter 1's world was refused as unreadable (a limit of 100 records; it has 74). And the next part.

## The guest's co-op save (2026-12-16, v0.5.12)
`coop8_coopsave.lua`; design: `docs/superpowers/specs/2026-12-16-coop-save-slot-design.md`.
- **The list:** `coop8_coopsaves.txt`: slot, host (the session owner's id, or without a session CoopNet's friend), time stamp, chapter,
  main flow step. A slot counts only while the game's own time stamp for it is the listed one: saved over by the player's
  own game, it comes off the list. Written only after the slot's stamp moved; until then the write is noted in
  `coop8_coopsave_pending.txt`, before the disk, so a crash in between loses nothing (found by the review). Still listed with
  another stamp (another PC, the mod off) = in doubt: co-op, no checkpoints, told to save in an empty slot.
- "Behind" compares the chapter and its main flow's number in the game's own progress list (ProgressiveNumberList): the loaded
  flows read empty for a frame now and then (12 of 17612), which looked like step 0.
- **The gate**, at `SaveLoadManager.SaveViaStart` (the last step before the disk): in the host's world or a co-op save only an empty
  slot or this host's co-op save. Slots that can't be read, a host not known, a script that fails: nothing is written.
- **Checkpoints:** slot 0 becomes the co-op save's in a pre-hook on `StartSave`; held back while the host's world is at an earlier
  point than the save (said once).
- **Typewriter:** opens there. A refused slot ends `SlotSaveFlow` as the screen's own Close does (`checkend` answers 2, slot -2).
  Never `SaveLoadFlowManager.requestCloseSaveloadgui`: it sends the game to the title screen.
- **Loads:** Continue and every Restart ask for slot -1, read from the disk; the game picks (slot 0 with a newer slot 20 there, the
  system save blocked), so the mod goes by the slot really loaded. A pre-hook on `StartLoad` sends the next one to
  the co-op save (joining, "Continue co-op game", a Restart in one) or the newest own save (a Restart anywhere else too).
  Another host in the session doesn't refresh the copy of this world: their world would get this one's things. After a load `<slotIndex>k__BackingField` is
  the slot really loaded: listed = in a co-op save, else the own game. Kept over a reset of the scripts (`coop8_coopsave_now.txt`).
- **Lei, weapons, upgrades:** `coop8_kit.lua` keeps a record for each co-op save (`coop8_kit_slot<n>.txt`) besides the own one.
- **Tests** (nothing written to disk): `t_coopsave_rules`, `_state`, `_menu`, `_write`, `_kit` (in the suite), `t_coopsave_typewriter.py`
  (one bot), `t_coopsave_play.py`, `t_coopsave_soak.py` (two). One real write (`t_coopsave_real.py`, slot 20, 2026-12-16): same
  time stamp after a relaunch, loaded with and without the mod at the same place, step and Lei. **Not tested: two people.**

## A guest with no save (2026-12-16, v0.5.13)

A player who has never saved joins straight into the host's world. Design: `docs/superpowers/specs/2026-12-16-no-save-guest-design.md`.
- **How:** `requestLoadGameJump(false)` without a `StartLoad` before it makes the game put in an empty list of records; the mod puts the
  host's 848 in. In play ~12 s later, from the main menu, the game over screen and from a game being played. The host's statistics and
  tutorial records are emptied first (in place: records made by the mod were ignored by the game).
- **"No saves" is three yeses** (`coop8_coopsave_none`): no used slot in the game's own table, a main menu with New Game but neither
  Continue nor Load Game the last time it was open, and no `.bin` but `data00-1.bin` in the Steam folder (CoopNet: `saveFiles=`). One no
  or "not known": today's way. The answers are in the log when they change ("no used slot: ...").
- **Once in the host's world without a save**, that is kept beside "in the host's world" (`coop8_hostworld.txt`: "no save under it"): after
  "Reset scripts", or when one look fails, only the game's own table is asked. Otherwise a Restart went to the game's own, which
  hangs, and the first typewriter save could be refused (found by the review). Gone with the first save.
- A load asked for without a save counts only while the game has read none (0 records; a real save has hundreds): if its jump never
  came, the player's next own load stays their own.
- **The world is tried once before the jump**, because an empty load can't be left: the loading screen runs for good and takes no
  other jump (bot A). If putting it in still fails then, it is done again record by record; failing that: close the game.
- **The view:** the jump writes the view of the last game played into `isBootTPSModeFlg`, over what was set before it. The player's is
  set right after the jump.
- **Restart:** the game's own, with nothing on the disk to read, hangs behind its error box. The mod skips it (the four handlers return
  nothing) and loads the host's world again, with the guest's things. After the first save everything is the ordinary way.
- **Tests** (nothing written; the bots' saves hidden from the game, `snip/ns_hide.lua`): `t_nosave_rules`, `_swap`, `_start`, `_retry` (in
  the suite), `t_nosave_join.py`, `t_nosave_pause.py` (two bots). **Not tested: an account really without saves, two people.**
- **The long test** (`t_nosave_soak.py`, 2026-12-16): 30 rounds through 10 starts of the host (8 chapters, 2 saves), the guest following
  by the menu, a Restart and F9 in turn: 29 whole; in the other the host's bot never reached its main menu (once in ~75 trips, not in 18
  repeats; cause unknown; `ch_start.py` prints what the game waits for). No script error, memory level, saves unchanged. Then on from
  Chapter 1 into the village: it found the bug below.

## The guest left the host's world at a chapter change (found 2026-12-16, fixed in v0.5.14)

- **In v0.5.10 to v0.5.13:** the game goes from the prologue to Chapter 2_1 with the call New Game uses
  (`SceneTransitionManager.requestNewGameJump`). The mod took it for the guest's own New Game: no longer in the host's world, the co-op
  save forgotten, newer copies stopped, and **the next checkpoint was let through to the guest's own autosave** (the bots' guard stopped
  it). For every guest in the host's world, with or without saves. The record of Lei and weapons started fresh too.
- **Fix:** `coop8_own_new_game` (coop8_ghost.lua): a New Game is one from the main menu; anywhere else the story goes on and nothing changes.
- **Tests:** `t_chapter_newgame` (in the suite), `t_nosave_soak.py 0 on`: past the change still in the host's world, both checkpoints
  refused, two newer copies, a Restart in the village with the guest's own Lei. The later ones: below.

## The later chapter changes, and a finished game (bots, 2026-12-17, after v0.5.14)

- **How the game goes on** (its code): `requestNewGameJump(next, false)` for 1 -> 2_1, 2_7 -> 3_1 (Chris), 3_1 -> 3_122, 3_122 -> 3_2 (Ethan);
  `requestChangeChapter_InGame` in the village (2_1 -> 2_2, 2_2 / 2_3 / 2_4 / 2_8 -> 2_6, 2_6 -> 2_3 / 2_4 / 2_5 / 2_8, 2_5 -> 2_7), asked by a doorway
  (`trg_ReqChapterJump`) each player walks through; `requestEndCreditsJump` after 3_2.
- **Run** (`t_chapter_story.py`, the host's story pushed on, the guest without a save following): 2_7 -> 3_1 -> 3_122 -> 3_2 -> credits, and
  2_1 -> 2_2 through the doorway. At each: still the host's world, the same character, Chris with the host's bag and Ethan with the guest's own
  Lei again after him, no checkpoint written. A Restart after each (not in 3_122, a short scene) came back at the host's step.
- **Found and fixed: the finished game couldn't be saved.** After the credits the game offers a save; no chapter is loaded there, so a guest was
  told "the mod couldn't tell whose it is" for every slot. Now the place is "TheEnd" while `app.EndingSaveFlow` is there. No checkpoint of a later
  game with that host goes over it (a typewriter can). Loaded on its own it is a New Game+, as ever, and the player is told.
- **Found and fixed: a guest who had finished the game couldn't join from the main menu.** The game makes a New Game+ of a save made after the
  credits (`GameRecordManager.canLapNewGame(slot)`), so Continue showed the difficulty choice instead of the host's world. Now the answer is no
  while the load brings the host's world, and only then. Seen by marking the bot's slots as finished in memory, with and without the fix.
- **Tests:** `t_finished` (in the suite), `t_finished_join.py` (two bots; `off`: without the fix). Suite on B 129 pass, 15 skipped, 0 fail.
- **The bot that never reached its main menu**: the title screen is asked for, an old one still closing is taken, and it closes. 1 of ~3
  quick trips by script at worst, 0 of 38 with ~0.05 s more between two steps of the script; not reproduced on purpose, and not ruled out for
  a player who quits to the main menu. Asking again helped nearly every time (`ch_start.py` does now); `snip/title_trace.lua` logs it.
- **Not tested:** the village's other doorways (2_2 stops at step 400: the castle's fights and puzzles), a real finished save on the disk,
  two people.

## The village's areas, and the black screen before the main menu (bots, 2026-12-17, after v0.5.15)

- **The other doorways couldn't be reached in the bots.** Pushed on with the game's own "next", each area stops before its doorway:
  2_3 at step 1900, 2_4 at 1200, 2_5 at 2200, 2_6 at 1600 (its last step, but its doorways load only near them), 2_8 starts with no
  story; the steps wait for a boss, an item or a scene the bots can't play. The owner's slots end in the castle at the latest. The guest's
  side of a doorway doesn't depend on which one it is (2_1 -> 2_2 passes); the code that orders chapters was read instead.
- **Found and fixed: checkpoints in the side areas were refused.** The save gate ordered chapters by their numbers, but the village goes
  2_2 -> 2_6 -> 2_3 -> 2_6 -> 2_4 -> 2_6 -> 2_8 -> 2_6 -> 2_5 -> 2_7: a co-op save last written in the hub made every checkpoint in House
  Beneviento, the reservoir and the factory "behind" ("checkpoints aren't saved"). Now `coop8_coopsave_behind` asks the world's own
  progress list (`LevelFlowManager.ProgressiveNumberList`: every flow's step, kept for the chapters it isn't in) how far it went in the
  save's chapter; the numbers decide only when that says nothing. `t_coopsave_rules` 61/61 (11 new cases, 5 failed before).
  (The other uses of the numbers only choose words, or matter for a moment during a doorway.)
- **The black screen before the main menu, found:** a game started from outside the menu's own code (a script, the mod) ~0.1 s after the
  title is pressed leaves the title half destroyed (`GUITitle.onSuicide` without the driver's end). The next trip to the main menu gets that
  title back (`createGUI`: "there already ... valid true"), it finishes going, and nothing is shown: 10 of 50 trips in `results/trips.py`
  (two bots, starts right after the press); 0 of 33 with starts from the frame's update, or 1.2 s after (`t_title_lost.py`).
  The mod's guest start can come at that moment: the main menu counts as drawn the moment the title is pressed (it doesn't exist before).
- **Fixed:** the guest's start (`follow_start` / the waiting start in coop8_lobby.lua) waits till the main menu has been there 1.5 s
  (`L.menu_since`), without a word. `t_title_wait.py` (a join the moment the title is pressed): before 3 of 3 starts 0.1-0.4 s after the
  press, now 1.7-1.8 s, and the next trip's title came. A player who quits to the main menu by hand: not affected (the game's own
  menu code starts it). The test harness still asks again when it happens to a bot (`ch_start.menu`).

## Lists that read as empty now and then (found 2026-12-16, fixed in v0.5.13)

- About 1 call in 1000, REFramework gives a list (an array from `findComponents`, say) as a plain object without `get_elements`
  (54 of 56358 calls, bot B). 28 places in 15 scripts took that for an empty list, for that one look: the story flows (joining,
  catching up, the menu), doors, enemies, items, props, reviving. No fault seen in play is known to come from it.
- `coop8_elements` (coop8_story.lua) reads such a list entry by entry with `GetValue`, the same as `get_elements` gives (not `Get`:
  numbers come unboxed). **Every list is read through it.** 26820 readings of the flows after it: none empty, 17 such objects met.
- Tests: `t_elements` (in the suite), `t_elements_world.py` (a whole world written both ways: the same text).

## Bag changes could crash the game (found 2026-12-15, fixed in v0.5.11)

The host crashed as Chapter 3_2 started, 11 ms after a friend's key item went into its bag. Two crashes of 2026-11-27 and -28 had looked
the same and were put down to loading. **Cause:** the mod put items in the bag and took them out around `UpdateBehavior`; repeated, that
crashed a bot within about a hundred changes, each time releasing an object in whatever ran next (the camera, the tutorial lists, the
game's own clean-up), so one change rarely shows it. Not the cause: how the new item is held, or making an item without adding it.
**Fix:** every change to a bag (key items, gifts, discarded ammo, weapons and Lei put back after a load) runs inside the inventory's own
update, `app.InventoryManager.doUpdate` (`coop8_bag_jobs` in coop8_items.lua, coop8_kit.lua). **Tested:** `t_bag_stress.py`: the old code
crashed each time it ran, the new one did 3,600 changes; `t_bag_update` (in the suite). After the fix: the suite 115/130 PASS, 15 SKIP, 0 FAIL;
`t_give_e2e`, `t_drop_e2e`, `t_story_box`, `t_kit_load` pass. Whether past crashes in playtests were this one
isn't known. Other calls that add things to the game's lists (an item put on the ground, enemies brought out) haven't been stressed so.

## Playtest 2026-12-05: found and fixed (v0.5.9)

Owner in third person as Chris (coat), host; the friend in first person, guest. Both logs, the friend's crash log and the friend's video. Tests in dev/bottest (snip/*.lua through run_tests.py; *.py with two bots, some with real keys).

| What the playtest showed | Cause | Fix | Tested |
|---|---|---|---|
| The friend's character change never showed; the friend's join ended in "Couldn't join"; the knife in the friend's hand never showed | For the friend's whole first session nothing their game sent on Steam's reliable channel reached the owner's (~1900 events: looks, the knife, joins), while their quick packets (moves, snapshots) and the owner's events came through. Both games had dropped and made again their Steam link as the lobby formed | CoopNet sends events in quick packets with its own numbers, acknowledgements, resends and order (`R8E2`, to a friend whose plugin says `R8K2`; `R8E1` on the reliable channel to older plugins); a friend no longer linked is only no longer sent to, its Steam session isn't closed; `@R <run>` on coopnet_rx.txt's first line tells Lua its CoopNet started over | `t_ev_reliable.py` (every reliable packet lost, quick ones lossy and late: all events, in order, none twice), `t_ev_compat.py` (a v0.5.8 plugin on the other side), `t_ev_restart`, cstest |
| The friend couldn't open the inventory after taking the knife, even after loads | The knife tutorial's crate (sm83_015_Tutorial) was broken in the friend's game by the owner's break, not the friend's knife; the tutorial waits for a knife hit on a crate that is gone and holds the player's inventory shut (restrainInventoryCounter), again at every load | That crate is each game's own; in Chapter2_1, with the knife in the bag, a hold that has lasted 20 s of plain play is let go once (`coop8_items.lua`) | `t_tutorial_hold`, `t_inv_hold.py` (real keys) |
| The owner got stuck examining the truck key while the friend took it too | The friend's pick-up took the key out of the world under the owner's open examine screen and put it in the owner's bag; the screen never closed. The key is a bundle the pick-up opens, so the owner also got the unopened bundle | The friend's pick-up waits while our examine screen (DetailSearch) is open and 2 s after; key items come only with the friend's `ikey` | `t_pick_examine`, `t_key_bundle` |
| In the cellar the friend saw the owner crouched in the air; under the cabinet the two bodies overlapped | Two players in one scripted move: each body is placed right, but the other player, 4 s ahead in the same crawl, is drawn above or inside you | The friend's body is hidden within 0.5 m of your body or camera (seen again past 0.8 m), and while you are in a scripted move the friend has been in within the last 60 s | `t_ghost_close`, `t_same_move` (with the event's own key: it never fired live before), `t_same_move_live.py` (two bots on one lever: hidden 100% of the move, drawn 100% before it) |
| "Some co-op buttons trigger a restart" | The drawn co-op menu (F9) lets every key through to the game: opened over the pause menu, the Enter on "Go to my friend" also chose the pause menu's Restart, and its question box took the next keys | The drawn menu opens only in plain play and closes when a game screen shows; F9 over the pause or main menu opens that menu's own Co-op page | `t_f9_pause.py`, `t_pausemenu_input.py` (real keys) |
| Farmhouse: the owner went into cutscenes late and Elena never came out | The friend's game took two story steps in one frame (c02_1_Main 800 -> 1000 through 900, whose node moves c02_1_CultHouse 0 -> 50); the owner's game took the farmhouse's first, then Main's, which moved the farmhouse on again 0.8 s later and cut node 50 (where the villagers come out) short | A waiting "...Main" step that came with another flow's step goes first | `t_flow_order` |
| "An auto catch up feature so the friend is always on the same page as the host" | (a story step can be missed) | The guest asks the host where its story is every 90 s while nothing is going on (less often while the answer leaves it behind on the same steps) and takes only the steps it is behind on, forward only; an ask that has waited 60 s says in the log what holds it (a scene, a load, story steps waiting); "Catch up to the host" on the co-op menus runs the join's catch-up again | `t_catch_up`; `t_catch_up_live.py` (two bots: the guest drops a host step on purpose and is on it again by its own ask 9 s and 72 s after the miss; with a scene in the way for 70 s it logs what held it, then asks) |
| Chris's coat flares further and further while paused | The flare turned the coat's strands on top of what the animation left; paused, nothing resets them, so it compounded every frame | A strand that still holds our last turn is left alone | `t_flare_pause`, `t_coat_pause.py` (real keys) |
| (video) Heisenberg's coat cloth doesn't move | The chain moved the coat part's bones, but the coat part draws the body's own bones (SameJointsConstraint): the chain's work was thrown away, the coat hung like a stiff tube. The gallery chain has no nodes for the front-left strands | Just before drawing, the body's coat bones take the chain's turns; the front-left strands mirror the front-right ones; written absolutely, so nothing builds up while paused (it had grown to 10^38 m, then NaN) | `t_coat_follow.py`, `t_coat_pause.py`, `t_coat_still` |
| (video) "My character is always in a fighting stance when he has the knife out" | Chris's own knife idle is his fighting guard | Chris's plain knife poses (2000-2036) play Ethan's third-person clips (what the player sees themselves do); his aim, slashes and guard stay his own | `t_look_knife_hold`, `t_look_knife_rebuild` (on every body built again: the clip list is kept for good) |
| (video) The lycans aren't completely in step | A lycan's joints looked up in its first moments went stale, and every snapshot and drawn frame called them again: 26550 game exceptions in a few minutes, in both games. (A lycan that "wouldn't die" for 15 s in the friend's log was the friend's pause menu: a kill lands when the game runs again.) Lycans changed hands every 9.6 s at the median, 5 of 67 under 3 s | Joints looked up only after 1 s out, a failing call drops the lookup, looked up again at most every 0.5 s | `t_ep_joint_stale` |
| The friend's crash in the barn (c0000005; the same spot as on 2026-11-30) | Both crashes came 0.3-0.45 s after the barn's rallying lycan (c02_1_Barn_01/em1240_SpawnInfo_I_Eat, entrance "Inspire") came out in the friend's game on the owner's word, after its request had waited for a pool slot | A spawn point whose entrance is "Inspire" is left to each game's own story; an enemy that just came out plays its entrance as the game's own for 1 s before it follows the friend's; a finished lycan is put back in the pool at most twice, 10 s apart | `t_crash_guards` (not reproduced: the cause is inferred from the two logs) |
| "The first person player is still faster than the third person" | Not found on the bots: sprint 4.18 / 4.15 m/s, walk 2.64 / 2.65, diagonals and a 90 degree turn alike, the same scripted moves in the same real time in both players' logs (within 2%). Third person only starts up 0.1-0.2 s slower (the game's own feel). A game under 30 fps or with long stalls runs slower than real time: everything in it, its player too | Nothing changed in movement; a game running under 95% of real time over 30 s now says so in its log | `t_slow_game` |
| No first-person fence vault on the friend's body | Not found: both games sent the forest fence's move (sm80_387, the same clip), neither logged a problem playing it, a first-person body does move through scripted moves on the bots | Waiting for which fence and what was seen | - |
| (found in the logs) 26 "friend restarted: sample history cleared" in one second after the friend loaded | While a game loads it sends nothing for ~4 s; the samples from before, still among CoopNet's last 32 and over 5 s older than the newest, were taken for a restart on every read | Only samples after the last one taken are judged | `t_rx_gap`; live: no reset on bot B after bot A's load (26-30 before) |
| "Doors aren't synced properly" | Two causes in the logs. (1) For the friend's whole first session none of his door moves reached the owner's game (14 of them): the dead reliable channel of the first row. (2) A door the friend opened shuts by itself here a few s later once nobody is in its keep-open box (4 x 4 m around the doorway); with our player 2-4 m away, past that box but within the 4 m that counts as "our player did it", that close was sent: the friend unlocked and opened a house door with his key (sm81_015, 09:28:27) and the owner's copy shut it on him 2.9 s later. (Also seen once: the owner's push of the square's double doors didn't open them in the friend's game while he was in the temple gate's close-up; both games had them shut again a second later) | (1) the reliable events of the first row. (2) A door the friend opened is the friend's here until our player pushes it or it is shut here again: how it swings and shuts by itself here isn't sent | `t_door_noecho_near` (fails on v0.5.8: the close went back; with the fix the door tests pass 7/7) |

## Small gaps closed 2026-12-15 (v0.5.10)

Found by reading other RE Engine co-op mods (`dev/re8_coop_map/other_mods.md`), confirmed in ours, fixed and bot-tested.

| What | Before | Now | Test (bots) |
|---|---|---|---|
| Going to a friend who falls, or who just died for real | moved there, into the same fall | refused with a line saying why; the join's, the story's and a locking door's own moves wait and try again. A friend who is only down is still gone to: that is how they get up | `t_goto_safe`, `t_goto_fall.py` |
| Enemies while one player is down | stayed with the downed player's game | `edown 1` / `edown 0`: the standing player's game runs them, whoever is nearer. The one whose killing grab it was stays till the friend is up | `t_enemy_down`, `t_down_handover.py` (a made-up game over), `t_down_fight.py` (really taken down) |
| An enemy the game forbids to die (bosses, till their last phase), killed by the friend | our copy stayed at 1 health | its askers are taken off (`app.EnemyOrder.ForbidDieRequester`, `removeForbidDie`), only on a copy that follows the friend's: one our own game runs keeps its protection | `t_forbid_die.py`, on lycans. No boss fight tried |
| A grab on your friend | played out, 2.3 / 4.0 / 7.5 s by its kind | a hit or a kill on that enemy ends it (`app.GrappleEventController.forceEndGrapple`; `interruptGrapple` does nothing). Lycan, castle and factory kinds; a boss's grab plays out | `t_enemy_rescue`, `t_grab_rescue.py`: over 0.02-0.03 s after the hit, walks after. Lycans only |
| The lycan whose killing grab took you down, once you are got up | **found by these tests, also in v0.5.9**: stayed frozen in the grab for good, and no enemy grabbed that player again | the whole grab is ended before the player's half | `t_down_fight.py` |

`lycans.py` brings lycans out from a save made after the barn (slot 3): the old barn checkpoint is gone from "latest".

## Full audit 2026-12-18 (after v0.5.16; not released)

Every shipped script, the network plugin and both installers were read again; each finding was checked before a
change, and each fix has a test that failed first. The record is dev/audit/2026-12-18-ledger.md (status per item).

- Network (CoopNet): event numbers no longer wrap every 11.6 days; size limits on events and snapshots; no duplicate
  re-sends after a quiet spell; received events past the limit dropped in a known order (counted); a damaged config
  is put aside instead of stopping the plugin; IO errors no longer replace the status file; wild numbers in player
  samples refused; the two games' mod versions are compared at the hello ("modver").
- Saves: the co-op save list has a backup copy and survives a BOM or a bad read; an unknown loaded slot no longer
  counts as the guest's own save; chapter order for checkpoints by story order; "Continue co-op game" waits for the
  main menu and handles a finished save as the game's own Continue does.
- Enemies and revive: spawn and kill requests wait for a settled world; a real death while the friend is down is
  told ("gameover"); being down pauses during cutscenes and loads; a friend in another chapter can't count as
  coming to revive; a friend's waiting marks are forgotten when we load alone.
- Story and goals: a joiner not following keeps its own goals; a jump to a node our tree lacks is dropped; the
  pool list and played-scene list start again after our own Restart / load.
- Items: key items checked by category and count; a guest's re-sync sends no key items (the host leads); "each
  your own" judged on our own rolled item too; a gift the friend never took comes back after 120 s; a supply pick
  is sent only with "Supplies: One shared world" set here.
- Doors: a friend's shut isn't applied while our player is in the doorway; the door re-sync reads only doors still
  in the scene.
- Friend's body, guns, carried baby: a downed friend's body no longer stands up for a moment; muzzle flashes with a
  negative effect id; the gun goes on the joint the friend's game uses (it was always the right hand); the baby's
  blinks no longer rebuild the whole model; the resource line can't break on an empty path; non-finite hip numbers
  dropped; the game-update callbacks are guarded whole and repeating errors are logged once.
- World check: a difference it left is tried again when its values change.
- Installers: a Steam library path with non-ASCII letters is found (Windows); an interrupted .NET extraction is
  put in again whole (Linux); an earlier dinput8.dll backup is never overwritten, and uninstall names the backups.

Left for the owner to decide (not built): one kit record across playthroughs (C2), the host's Restart removing
supplies it picked since the checkpoint (C9), a former guest handing out its own world (D8), a friend's party list
in direct play (E15), the guest keeping its own key items in the host's world, parties of 3-4, the DLC.

## The co-op lobby (bots, 2026-12-21, in v0.5.20)

In a session the main menu's Co-op page is the session's lobby: who is in it (name, character, view, Ready) on the
left and standing in the castle's main hall as their characters. Measured on the bots:

- Who's in a session: Steam's lobby member data (SetLobbyMemberData / GetLobbyMemberData) carries each member's own
  look, view, ready, difficulty and mod version (CoopNet "session me <key> <value>"; each member writes only its own).
  It reaches the others within ~3 s on real Steam (bot B). coopnet_session.txt has one memberN line per member and
  self=. The host's difficulty reads empty at the main menu (getDifficulty has no named value there).
- Ready: a guest picks Ready; a host's start (the page's or the game's own Continue / Load Game / New Game) is held
  while someone isn't, with "Start anyway". lobbystart carries the anyway flag as a 4th field; v0.5.19 reads only the
  3-field line, so both are sent (one start: the same stamp). A guest that wasn't ready stays at the menu, sees "is
  playing" with the host's chapter, and picking Ready there joins the game.
- The menu's field: no character's files are loaded at the main menu, Ethan's third-person ones included; a body is
  built once a probe object with each of its meshes has joints (about 0.3 s each, one character asked for per second,
  10 s then Ethan). The stand clip (bank 0, clip 10) binds a frame or two after the bank is set up; the body stays
  hidden until it does.
- Only the lobby page has the field: the game's own main menu, in a session or not, keeps its own camera, logo and
  list (owner 2026-12-21). The menu's own camera looks about 44 degrees up at the scarecrow: nothing on the ground
  shows. While the lobby shows, the mod holds its own camera (the menu's place raised 1.4 m over the tall grass,
  heading -180 near the menu's own -145, 12 down, FOV 50: the snowy path by the fence) after LateUpdateBehavior and
  again before BeginRendering (set before the late update, only the FOV held), and gives the menu's back exactly.
  Turned the other way (heading 30, first try) the view showed the scene's unbuilt back, its textures missing.
- Pictures in the game's own GUI: via.gui.png.createPngTexture(bytes) and via.gui.Texture.setPngTexture draw a PNG.
  A GUI parent takes only one unnamed element of ours (a second addChild returns false); a made element can't be
  named (no setter; copyProperties doesn't copy the name) and a Texture holds no children: the four view icons hang
  one under each of four menu panels (main, main/c_bg_main, main/c_layout, main/c_layout/c_ver).
- The lobby's place is the castle's main hall (owner 2026-12-21: flat ground, "the main room of the castle"; on the
  menu's path everyone's feet were in the slope), coop8_lobbyscene.lua. The menu's scene holds the game's chapters as
  folders, all off: `Chapter` > `Chapter2_2` > one folder per room. `via.Folder.activate` loads one once its parent is
  active: the hall's two rooms (`st11_Env/st11_016_MainHall_In2F`, `st11_017_MainHall_Pr2F`) are up 0.8 s after the
  lobby opens, at the game's own coordinates (floor y -8.70). Its lamps are in
  `Chapter2_2_Light/Area02_time/Area02_morning/st11_017_MainHall_Pr2F` (15 lights, 2 cube maps), there but not drawn
  until that folder's DrawSelf is true (the game switches it by where the player is); the same for the room's light
  probes (`Area02_Probe_morning/st11_016_MainHall_In2F`). The menu's snow is one object,
  `effect_snow`, that follows the camera: hidden while the hall is up. `deactivate` on Chapter2_2 takes all of it out
  within a frame; "Chapter" is put back off at the menu. The screen is black while it loads.
- The hall's light (owner: with the menu's lights left on it was "a little too light"): the menu's own outdoor light
  (its moon `DirectionalLight_n`, sky light and probes: `MainMenu/MainMenu_<time>/Light/<x>/Area01_Common_<time>` and
  `MainMenu_probe_<time>`) isn't drawn while the hall is up. The hall's lamps alone read near black at the menu's
  exposure (tone mapping EV 3, white point 7-15; the castle in play has white point 2-5), so the camera's
  `via.render.ToneMapping` gets EV 0.8 and white point 2-5 just before BeginRendering each frame. Set from
  re.on_frame it doesn't hold: `app.ToneMapController` writes its own values every late update, which is also what
  puts the menu's exposure back the frame after the hall goes. Only Morning seen on the bots: where those folders
  aren't found, the menu's light and exposure stay.
- The light on the characters in the hall is its light probes (`via.render.LightProbes` in the probes folder,
  Intensity 1.0), not its lamps: with each lamp, the castle's sun and the camera's assist light switched off in turn a
  character's brightness didn't change; with the probes off it halved, the hall behind unchanged (its own light is
  baked). Owner: Rose "a little over exposed", the front light "a bit softer": Intensity 0.75 while the lobby is up.
  The object is made anew with each load of the folder (1.0 again); it is set back before the folder goes all the same.
- Staggered (owner 2026-12-22): the players stand 0 / 0.65 / 0.15 / 0.6 m behind the old line, slot by slot (coop8_stage.lua's
  BACK); nobody nearer (Lady Dimitrescu's hat fits as before), evenly apart as seen, the 4th not further back (Chris was lost in
  the dark there). t_stage_stagger; pictures with 2, 3 and 4 players and The Mercenaries' four.
- The lobby's characters gesture now and then (owner 2026-12-21: the shiver and the look at the hands). The player
  banks hold the story's first-person reactions as whole-body clips: Ethan's (Heisenberg plays Ethan's) 9080
  `General_1040_Stage_Reaction_Cold` and 1010 `..._Dollhouse_A`; Rose's 1010 only; Chris's neither (8670 `..._Shake_A`,
  a shift of weight, for him). Read from each body's bank (`getMotionInfoByIndex`), one body at a time, blended 20
  frames in and out of the stand loop; a one-shot clip stops on its last frame. `t_stage_idle`.
- A page shorter than the game's list scrolled with the mouse wheel (owner 2026-12-21: "Online Store" under the
  lobby's lines, "Start the game" gone for good): `via.gui.ScrollList` counts its entries by ItemMax for its own
  `next()` / `prev()`, its rows in use by ItemCount; both are now the lines shown. `t_menu_wheel`.
- The game starting with the hall up: every `SceneTransitionManager.request...Jump` (10 of them) is hooked and the
  hall is let go in that call, before the game loads its own chapters (t_lobbyscene_start.py: the castle's own
  chapter and another). Where the hall can't be loaded (8 s), everyone stands by the menu's path as before, each on
  the terrain's height (`via.physics.System.castRay`; the path slopes sideways).
- Native GUI lessons (coop8_lobbyui.lua): `a:copyProperties(b)` writes a's properties ONTO b (a new text's plain look
  went onto the game's menu rows); an element made and let go in the same frame crashed the game seconds later in
  unrelated code (twice): every element is kept referenced 2 s after it is taken off. Draw order is by Priority.
- The menu's list (main/c_layout/sl_list) can be moved: its rows' click zones (MouseHitController units' hitArea) move
  with it. The logo is main/c_intro ("resident evil" is c_logo, "VILLAGE" its sibling title).

To check in a real two-player session (the bots can't: one Steam account, stood-in members, Morning only):

1. Host a session, friend joins: within a few seconds both stand in the castle's hall with the right name, character,
   first / third person icon and Host / Ready / Not ready, in both games. Everyone's feet are on the floor.
2. The hall: lit by its chandelier and lamps, no snow indoors, nothing flat grey or untextured (the armour by the
   wall), at whatever time of day your menu shows. Opening the lobby: black for under a second, then a fade in.
3. Change your character on the lobby's page: your body changes in both games.
4. The friend picks Ready, then Not ready: the tag over their head and the card ("Waiting for ...") follow.
5. Start with the friend not ready: the page says who; Start anyway starts for everyone, Back waits.
6. Continue, Load Game and New Game from the lobby, each once: the game loads as usual (no hall left behind, no
   crash), both arrive together. One of them into a castle save (the hall's own chapter).
7. Leave the session, and Back out of the lobby: the game's own main menu is as it always was (scarecrow, snow, its
   own list and fonts). The plain Co-op page (no session) is as before too.
8. A friend on an older version of the mod in the lobby: they can't pick Ready (their menu has no such line); Start
   anyway is how you start with them, and their game follows as it did before.

## Found and fixed in the night of 2026-12-22 (bots, in v0.5.20; most were in v0.5.19)

- Enemies with the same name in one place shared one id: the wrong one could die or be left standing in the friend's game. They are
  numbered in the level's order now, the last one of a kind as "#2" so v0.5.19 means the same enemy (`t_enemy_ids`).
- An enemy the friend had finished off could stand up again in the other game (`t_done_copy`).
- Two doors with one name in one place: the switched-off one was followed, so opening or unlocking the other wasn't shared
  (`t_door_twins`).
- The world check wrote a line for every record only the friend's game had, hundreds at a time; now one line per kind (`t_check_log`).
- Restart (after a death) in a New Game the guest had followed loaded the guest's own old save instead: another chapter, 495 m from the
  host, with their old bag. It asks for the host's world now, like joining does. In the released mod; seen live before the fix
  (`t_new_restart.py` 3 of 9, now 9 of 9; `t_nosave_retry`).
- The co-op save of a guest who had followed a New Game was filed under the host's display name, not their Steam ID, so it wasn't found
  again at the next join (a name with a space lost it altogether). Filed by Steam ID; entries under a name are moved over when that host is
  met again (`t_coopsave_host`). In the released mod.
- That Restart, with an older co-op save of the same host on the disk, took the older save up as this game's: its checkpoints and its
  Lei and weapons record would have been written over. It stays without a save till one is made (`t_coopsave_host`, `t_nosave_retry`).
  Found by the review of the Restart fix, before any release.
- A cutscene of over 120 s that one game played for the other was skipped in both games by the mod's own watchdog. It looks at the scene's
  cut now and skips only one that stands on the same cut for 120 s (`t_scene_rule`). In the released mod; seen in Shadows of Rose's
  prologue (a 130 s scene).
- A friend's cutscene that arrived while this game was loading, or while one of its own was running, could be played before this game's own
  story started it, and that story then stood still. It waits for the load or the scene, and 1.5 s more (`t_scene_rule`,
  `t_rose_prologue.py`: both games through the prologue, every scene in full). The main story's opening runs the same in both games
  (`t_opening.py`, watched to the first walk with Rose).
- "Your friend is in a later chapter ... Load the host's world" came up when both were in the same cutscene and one game changed chapter
  2 s earlier. Two who were together are told only after 20 s apart with no scene running (`t_join_hostchapter`).
- Reading the friend's data while it was being written could, very rarely, give half old and half new text: read twice and compared now
  (`t_link_files`).
- REFramework is nightly-01480 now (owner's yes, 2026-12-22; before: nightly-01433, which can free the game's objects while they are in
  use: 7 crashes of 7 in a stress test, none with the new one; likely the barn crash, not proven). Updating from v0.5.19 replaces the old
  one without asking (`dev/test_installers.py`; done once with the real old file on a bot).
- The lobby: your own view icon can be clicked to change between first and third person (`t_lobby_view_click`). Mouse only.

## The opening with Rose, the first village door, the cutter gate (bots, 2026-12-21, in v0.5.20)

Owner, 2026-12-21: "only the host should hold baby rose and only he should get the little cutscene while walking up
the stairs but the other players hear it and have that flag checked"; "the first door you open in the village seems
to be really scrippted and isn't fully sync'd and for the gate you use bolt cutters on my friend didn't see the bolt
cutters when I opened the gate and then after it still showed the chain on the gate when I cut it but he could still
open it".

- **Rose** (`coop8_carry.lua`, "Only the host carries Rose"): a guest's game still wants her carried (the story asks
  for it), and the mod ends the hold at once: empty arms, the guest's own Rose hidden, the host's drawn on the host's
  body. The two fussing zones (the foot of the stairs, upstairs) answer only the host; the host's game tells guests
  when each fired (`wfussed x y z`: the guest's zone is switched off, the flag the game keeps) and passes Rose's
  sounds on (`wcsnd`). The crib is the host's to use; its scene is replayed for guests with Rose lent to them for it.
  A guest gets Rose back if the host is gone for 5 s or the guest leaves the session.
  `t_rose_host_only.py` 17 of 18 four times on fresh bots. The miss each time was the test's: a bot warped into the
  middle of the upstairs zone doesn't fire it (stood there up to 75 s); it fired each time as the host moved on to
  the crib. The check now sends the host through it: 17 of 17 (21:15; the guest's half of that check - "its upstairs zone goes off with the host's" - did not count, the guest's zone was already off; the stairs zone shows that path). The bots are muted: sound is checked by trigger
  counts.
- **The first door** (`sm81_051_WoodDoor_00_Door_EventOpen4`, `coop8_gimmicks.lua` "Scripted doors"): the pushing
  game's door opened, the friend's stayed shut. The door is two objects: the door, and under it its drawn leaf, which
  the slow push plays on. The friend's game got neither the leaf's motion (no interaction or save marker of its own)
  nor the door's finished logic (held back as a "passage": its event carries the player 2.9 m through the doorway).
  Now such a leaf is a shared prop and a door's logic goes to the friend at End. `t_door_event.py`: the friend's leaf
  plays the same 280-frame clip in step (frames 13..146 over the first 3 s), swings to 98.6 degrees, the friend's own
  player is never taken or moved.
  From End on the door is an ordinary one in both games (the leaf is hidden, the door drawn): unlocked, it opens
  when walked into. Checked with a real key in the friend's game after the push: shut -> pushed -> open, the player
  inside, no event. `t_door_event.py` 11 of 11 on fresh bots (10 of 11 once, the old check "the friend's door was
  seen open": see next line), 12 of 12 with `keys` (the test file itself, 2026-12-21 21:09) and 11 of 11 with B pushing.
  Not the same: the moment after the push. The pushing game's door ends held open by its event or as an open
  ordinary door (both seen, cause unknown); the friend's is shut when the leaf gives way to it, and opens for a few
  seconds only in the second case (then shuts by itself like any door a friend opened). So the friend sees the push,
  then a shut door. Both games put the door back to untouched when the area is left and loaded again (the game's own).
- **The cutter gate** (`sm81_154_FenceGate_00_DoubleDoor_CutOpen`, `coop8_gimmicks.lua` "Slots whose use is an event"):
  reproduced as reported. Its slot had no id (it sits straight under the gate), so nothing was sent; the doors came
  unlocked through their own states and the chain stayed. Now: the chain (a leaf under the left door) plays the cut
  in the friend's game in step, and when the cutting game's slot ends the friend's is ended too (`slotend`), which
  hides the chain. The friend's game is never set to the slot's Success: that takes its own player to the gate.
  The cutters (`sm90_056_ChainCutter_00_Set`, "The tool of a prop's event" in `coop8_gimmicks.lua`): a hidden child
  of the chain with no clips of its own. In the cutting game the event moves it onto the chain and plays clip 0 of
  the chain's own list on it (`sm90_056_Event_Cut_Chain`), frame for frame with the chain. The friend's game now
  shows a copy built by the mod (the cutters' mesh, a clip bank of its own with that list; the game's own cutters and
  their banks are not touched), at the chain, on the chain's frame, hidden again when the chain's clip ends. The rule
  is by name (a hidden child whose id + the state's name is a clip in the prop's list), so it is not tied to this
  gate; only this gate is tested. Seen in a picture from the watching game (`dev/shots/cutters_in_friends_game.png`).
  `t_cut_gate.py` 18 of 18 with A cutting and 18 of 18 with B cutting, each from two games at the title
  (`t_tool_clip_rules` 10 of 10). A game that loads the area after the cut gets the gate already cut (seen once, by
  accident: a bot restarted next to one that had cut it).
  Not the same: in the cutting game the cutters show 0.4 s before the clip and 0.5 s after it, moving in from where
  the player holds them; the friend's copy shows for the clip only. The friend also keeps the cutters in the bag
  after the cut (not looked at).
- **First person**: a first-person friend's shell-by-shell reloads, thrown explosive and grip / ammunition change now
  have their third-person clips on the body (`FP_SLOTS`, `t_fp_slots` 24 of 24). The poses of scripted moves
  (ladders, pushes, crawls) are the move's own clip now, not the first-person game's camera-turned pose: a
  first-person game sends no pose in a move (`coop8_ghost_pose_send`, `t_pose_send_rules` 9 of 9; live with a
  first-person actor `t_jack_smooth.py` 6 of 6, with a third-person actor 10 of 10; numbers in the row "Interactions
  seen on the friend's body"). Checked on one move, the shelf push; ladders and crawls use the same path but were not
  run. A mine being set has no third-person clip.
- **Pace by view** (`coop8_pace.lua`, `pace_keys.py`: a real W / W+Shift held 3 s on one straight lane, A in first
  person, B in third; `results/pace_runs.txt`). First person / third person as the game has it / third person now:

  |  | first | third (game) | third (now) |
  |---|---|---|---|
  | walk, top m/s | 2.61 | 2.62-2.63 | 2.62 |
  | walk, s to 95% of it | 0.27 | 0.23-0.27 | 0.29 |
  | walk, m in the first second | 2.25 | 2.25-2.28 | 2.20 |
  | walk, stop s / m | 0.24 / 0.18 | 0.15 / 0.06 | 0.26 / 0.21 |
  | sprint, top m/s | 4.10-4.13 | 4.08-4.11 | 4.11 |
  | sprint, stop s / m | 0.26 / 0.28 | 1.36 / 0.71 | 0.76 / 0.17 (2026-12-27) |
  | sprint, m in all | 12.2 | 13.5 | 12.1 (2026-12-27) |

  The pace was already the same. Third person started and stopped a walk quicker by two settings (AccelSec 0.20,
  DeccelSec 0.10 against 0.25 / 0.25): the mod now sets first person's values in a third-person game, and a walk
  measures the same in both views. The pace fully under water is set to first person's too (0.5 -> 0.35), on the
  game's live copy (since 2026-12-28; the setting before that): not measured in water. `t_tps_pace` passes in both views (set, put back, set again).
  **The stop from a sprint, matched 2026-12-27** (owner: "Fix both"). It was third person's end clip: 1.1 m further on with the left foot
  in front, 1.75 m with the right, against 0.46 m in first person (no keys: `stop_probe.py`, every frame). Three parts: the clip's own steps,
  the sprint fading out over 20 frames, and the game's SprintEndFirstSpeedRate 0.3. The clip now starts at 48 % of itself, where its steps are
  over, the fade takes 12 frames and the rate is 0: 0.37-0.49 m, standing within half a second, with a knife and a handgun. The feet move
  no faster than with the game's own clip (8-9 m/s at most against 12.5), and the friend's game shows the body stopping at the same place.
  A sprint that goes over into a walk never plays that clip (probed).
  Every weapon (2026-12-27, `t_sprint_guns.py`, 18 of them, handguns to the grenade launcher, bombs and the axe): 0.35-0.53 m, each with its own clip.
  Chris in Chapter3_1 has Ethan's settings and clips: 0.29 / 0.30 m against first person's 0.33 / 0.34, the same speed. `t_sprint_stop.py` (10 checks), `t_tps_pace`.
  Sideways, backward and aiming were measured 2026-12-01
  (same pace; aiming set to first person's then) and not again.

## Playtest 2026-12-19 (v0.5.17, the owner hosting in third person, the friend in first person; not released)

Found in the two players' logs and fixed on the bots; each fix has a test that failed first.

- The Duke and the story's characters (and bosses) are no longer brought out by the mod: the game brings them out at
  its own story step (the Duke stood invisible in the host's castle, in his cutscene too).
- Key doors: a key used in one game opens the door in the other (the castle's ring door took the key in both bags and
  stayed shut for the host): "keydoor <id>", the door's main switch set to End.
- A prop's puzzle logic that no one presses (the lantern puzzle's hidden wall in the castle cellar: open-looking for
  the friend but still solid) is shared forward only, never an event state ("<id>#P").
- Lit fires, solved props and broken props (the castle's windows) reach the other game within a second ("gsuccess",
  "gbroken"), no longer only through the slow world check.
- An enemy killed on the friend's word is never made a copy for 5 s after, and a copy gets its own AI back before the
  kill: its own death plays (the castle cellar's enemies didn't crumble for the player who didn't kill them; not seen
  live on the bots: the cellar's enemies don't come out where they stand).
- The handcuff chase: the story isn't moved on the friend's word, nor the inventory hold let go, while our player
  holds a story prop (the host stayed in cuffs after the chase).
- Characters' heights match Ethan's (Chris 8 cm, Heisenberg 6 cm too tall, Rose 5 cm short, so their hands missed
  drawers and taps); Ethan's own body no longer comes back after cutscenes under the chosen character.
- The friend's body: its standing pose is given 5 s, not 30 s, before it is shown; guns the player doesn't own
  (USM-AI, Dragoon, Gyrojet) are posed with a clip their bank has; the Gyrojet and the karambit use the handgun's and the
  knife's clips (their own types have no fire or swing clips in a game that doesn't own them). (The Gyrojet's rocket:
  `coop8_rocket.lua`, 2026-12-22.)
- The network plugin no longer stops a pass when the received-events file is being read (about 6 errors a second in
  the playtest: messages arrived late).
- New: enemy drops match (owner's choice: each picks up their own copy). The host's game picks the drop, the guest's
  game skips its own pick and drops the host's item at its own enemy, or rolls its own after 3 s without word
  (`t_edrop_e2e.py`: scrap x1 and lei x120 in both games, killed in either).
- New: enemy health bar (Co-op page > Settings > Enemy health, on by default): a thin bar over an enemy once it's hurt,
  by either player, fading 4-5 s after the last hit (`t_enemy_bar`; drawn checked on a bot's screen).

Then, before release (owner 2026-12-20: "fix all those issues first"):
- New Game together (approved: host's difficulty and view): when the host starts a New Game, "lobbystart new" carries
  "d<difficulty hash>v<t|f>"; a guest at the main menu starts it at once (no question, no difficulty screen;
  setDifficulty + setDifficultyForTakeOver + setTPSMode before requestNewGameJump, isBootTPSModeFlg after), its
  checkpoints go to a new co-op save, never its own autosave; a guest in play goes back to the menu (the game's way back
  ends on the title screen, which is pressed for it once it has been up 1.5 s) and starts it there (`t_auto_new.py`
  9/9: Standard third person from the menu, Hardcore first person from play; `t_lobby_auto_new` 16/16).
- No pause in co-op: with a friend linked, app.PauseManager.updatePauseState / updatePauseForModule get the pause
  request bits without the in-game ones (the pause menu asks 1, the inventory 32): the world, enemies and cutscenes go
  on under the pause menu, the inventory and the map, while PauseProxy and the screens still see their pause, so they
  open and close as usual (clearing PauseProxy's own bits left the pause menu unable to close). The System pause stays,
  but for a minimised window (2026-12-28, last section);
  alone nothing changes (`t_nopause_rule` 8/8, `t_nopause_e2e.py` with real keys).
- The hand-bite lycan (and any actor a cutscene spawns itself) is never brought out on the friend's word: it stood
  invisible in the host's game (`t_story_chars`).
- The first-person friend's sprint is sent as the third-person sprint clip (2035, was the walk clip 2030): the friend's
  legs sprinted under a walking body (`t_fp_sprint`).
- The Tab diagnosis line also gives the player's motion clips (layers 0-3).
- The friend's clock offset (our clock minus theirs) is the smallest gap of the last 10 s, no longer the smallest ever
  seen creeping up 0.5 ms a second (friend 2026-12-20: lycans "playing an idle animation for certain actions"). One
  sample with too small a gap (a clock that jumped) pinned it for many minutes: the drawn moment ran 0.3-0.4 s past all
  the friend had sent, so held grab poses were thrown away as they came - the copy of the grabbing lycan played its own
  clip and the grabbed player's body its own (bots after a long run; reproduced with the sender's clock 0.5 s ahead for
  1 s: old code still 0.38 s past 12 s later, `t_grab_view.py` 2/4; now back within 10 s, 4/4; `t_offset_window` 6/6).
  A big drop is logged ("the friend's clock: their samples came ... sooner"). `t_grab_view.py` now reads the drawn
  moment by the draw clock (it read os.clock since v0.5.8).

Tab not opening (2026-12-20, with the game's own type dump made in bot B): most likely Steam's overlay. Shift (the
game's run) + Tab is its shortcut; in bot B Shift+Tab brought the overlay up and every Tab after it went to the overlay,
not the game; 3 of the 4 playtest cases came while running (`wpose 2030`). Tab during a walk, a run, a back-step and
0.2-1.0 s after a weapon change all opened the inventory. The diagnosis line now starts "Shift held true/false"
(`t_inv_diag`), and the README says how to change the shortcut.

The first lycan house (2026-12-20, playtest 2026-12-19; not released):
- Its back window: a lycan rips the boards off during the fight, and both players climbed out through it; the house's
  step (c02_1_BarnFirstHouse 400) waits for a trigger outside the FRONT door, so the siege stood still until they
  walked round. In co-op, from the fight (250) until that trigger (500) a player inside the house can't climb out of any window
  (`coop8_story_window_blocked`, `t_window_shortcut`); climbing in, and every window after the door, is as before (the
  climb tutorial uses that window at c02_1_BarnMain 400). A climb starts inside
  PlayerTerrainMoveChecker.checkWindow (changing its answer afterwards didn't stop the vault), so a refused climb skips
  the check. Live (bot A, keys, the tutorial window with the same rule): blocked, the player stayed at the window;
  without it, vaulted 3.4 m through (keyed run made before the co-op-only check was added; not keyed since).
- Its breaking stairs: already shared since v0.5.18 ("#P"): the friend's "stairs End" and step 200 break this game's
  stairs (broken mesh drawn), move its step past 100, with no scene and no move of our player (`t_stairs_shared`; the
  stairs' End alone doesn't move the step: the game's own check is set by the stumble, the step comes with the friend's).

The guest's door test (`t_door_near`, failed in A after B's door tests since 2026-12-16): a door the friend opened is
"the friend's" until this game sees it shut, but the doors are looked at every 0.1 s; shut for one frame and opened
again, our own opening was kept as the friend's swing and never sent. A door the friend opened, seen shutting and then
opening here, is ours again (5 of 5 rounds pass after B's door tests).

The Gyrojet's rocket in the other game (2026-12-22, `coop8_rocket.lua`; before, only its muzzle flash). It is the game's own
app.GrenadeBullet (activateGyrojet / deactivateGyrojet), a pooled object with a mesh and a trail (effect 0/0 of its own effect file) hung on
the shot's app.BulletDefault, made only in a game whose player has the Gyrojet. That bullet says it all when it leaves: its place, its way
and the metres it goes a frame (0.7; 100 m at most). So `wrkt` and, where it ended, `wrke`; the friend's game flies its own copy of the
model and trail there, three made ahead once a friend has the pistol in hand. No hit of its own. Tested by firing one given in memory
(`t_rocket.py`, `t_rocket_rules`), and seen on screen.
Not fixed: the friend's crash in the first lycan siege (its dump hasn't arrived).

## Not shared yet (to do, roughly in order)
- **The host's world for the guest** (below): a guest with
  no save, keeping story progress made in the host's world. Not tried: over real Steam.

| What | Notes so far |
|---|---|
| Friend's hit reactions | hit clips (600-981) play on the legs layer and are sent as `wlegs` | bot-tested 2026-11-28: a hit on the bot played clip 644 on its own Ethan and on its body in the other game |
| Enemies that move and attack (lycans chasing) | sharing works for spawn/health/death; the copies follow the real ones through a fight (bots, the barn 2026-12-01: no copy over 3 m off for more than 0.2 s, `t_barn_follow.py`); not checked by eye in a playtest yet. The friend's finished spawn points and its other marks (`coop8_enemies.friend_done`, pending...) are forgotten when the friend loads or starts a New Game (`eworld load` / `new`). After the friend's Restart (game over or pause menu: back to their last checkpoint, `eworld retry`) their kills and finishes still waiting for an enemy to come out here are kept, and their game takes back the ones its Restart undid (`eundo <id>`: once its story has caught up with yours and the point stayed unfinished 10 s). Bots 2026-12-02: `t_eworld_load.py`, `t_eworld_retry.py` (a real game over and Restart), `t_eworld_forget`, `t_eworld_kind`, `t_enemy_recheck_rules`. Before, a lycan could go missing in one game after a reload, and a Restart went out as a load (the game's Restart calls its load 0.04 s later), so kills from before the checkpoint were forgotten |
| A lycan in the body of a dead one | the game keeps lycan bodies and uses them again. One that died as a copy kept its AI off, and in that game no hit hurt the next lycan in it (found by bots 2026-12-16; every version up to v0.5.10). Its AI goes back on when the body comes out again (`wake_body`). `t_reuse_e2e.py` (failed before, passes both ways), `t_kill_e2e.py` |
| Bosses | bot-tested to the end by two players 2026-12-23/24 (see the boss sections below): Heisenberg, Miranda, Urias, Angie, Moreau, Lady Dimitrescu's last form, the cellar daughter, the Executioner, Rose's last boss. Damage and aim put in by script. the armoury daughter 2026-12-27. Not fought: the daughter of the library (no script brings her out, see `t_library.py`), the boss of Chapter10_2_5 only walked past |
| Merchant (Duke), shop, crafting, upgrades | each player's own by design (owner 2026-11-30); your Lei, weapons and upgrades are kept across worlds and loads (`coop8_kit.lua`, see above); supplies can be handed over (Give an item). The shop itself isn't shared |
| Saving / loading in co-op | saving is blocked in test copies; real saves not planned yet |
| Climbing DOWN a ladder | Works, seen by the friend within 0.3 m all the way, first and third person (`t_ladder_down.py`, 2026-12-28). A bot's input for it: PlayerComponent.isWalkRequested true and inputDir (the stick's angle) 180; both read by PlayerMovementEventAction (`snip/_ladder_keys.lua`) |
| Handcuffed section (chase before the castle) | played by the bots 2026-12-24 (`truck.sh` gets there with real keys at the truck): each player's own chase and machine; the story waits for whoever still wears cuffs |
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
| Bad connection (150 ms lag, +/- 50 ms jitter, 5 percent loss) | Bot-tested with CoopNet's link simulation (`udpSim` in the config, dev only; since 2026-12-02 it sends a packet over 1,200 bytes the reliable way, as Village's Steam does: before, big snapshots went through it as quick packets and their stall never showed on the bots): short drop back as guest 18 s after returning; long catch-up from a Chapter 1 save over 33 s after reaching the host's chapter, 2 m from the host. Lag can make both games say hello twice: the joiner asks for everything twice (harmless). |
| Long session (90 min, bad connection) | Bot-tested: 8 drops (5 short, 3 long restarts), every join finished as guest beside the host, no mod errors, no crash; game and Lua memory flat (Lua 3 MB). |

## Performance (2026-12-23, v0.6.3)
Two linked bots at slot 3 in the village, `dev/bottest/profile.py` (A, nothing going on) and `perf_fight.py` (7 lycans out), each on
fresh games (a second profile in the same game counts A's callbacks twice: the first fight numbers of A were, only B's count):

| whole mod, ms per frame | before | after |
|---|---|---|
| quiet, bot A | 2.34 | 1.52 |
| lycan fight, bot B | 4.61 | 2.26 |

* **Enemies** (2.3 -> 0.6 in the fight): the scene's whole list was read every frame. Now every 0.1 s; between two reads each known enemy
  is only confirmed (`confirm`: spawn point alive, same body, body alive). Whatever reads `E.live` still scans. Checked against a scan
  every frame (`snip/_confirm_vs_scan.lua`): a fight with 4 kills and a load with 7 out, 0 kept wrongly.
* **Doors**: the same (`W.confirm`, scan every 0.5 s).
* **Events out**: each one opened and rewrote coopnet_ev_out.txt, 5 ms; three in a frame were the 14-18 ms hitches. In place now
  (coopnet_ev_out.dat, 0.015 ms) once CoopNet says "@O 1"; an older one: the .txt. The .txt keeps a mark of the newest one sent, for a
  CoopNet started again in the running game (`t_ev_reload.py`: without it all kept lines went out again).
* **Events in**: at most 4 ms a frame, one at least, in order (`coop8_ev_some`): the world check's repairs take 8-11 ms each (27 ms seen).
* **Gimmicks**: one look a frame (`coop8_gimmicks_turn`), registers read over two frames, the 30 s re-naming spread (90 calls over 4 ms
  in 30 s -> 1). **World check**: its groups are kept per census (a 23 ms spike after a join).
* Left: a single repair of the world check (8-11 ms, after a join), a tree with many props (up to 8 ms, rare).
* **Tests:** snip/t_enemy_confirm, t_door_confirm, t_look_turns, t_ev_in_place, t_ev_spread; t_ev_reload.py; cstest ev_out_in_place.
* Run for v0.6.3: both suites 219 of 246, 27 skipped, 0 failed; altar, masks, marks; m_all.sh (11 of 11); three players: fight, and a whole
  stage (28/28); four: the fight. A stage by four stopped twice as its next area loaded ("Present failed", three different games), as before.

### After the story and boss work (2026-12-24, not released)
v0.6.3 and this version turn by turn on fresh games (`perf_ab.sh <unpacked v0.6.3> <results>`): the PC itself measured slower than the day before
(v0.6.3: 1.52 then, 2.3-2.6 now), so only numbers from one run may be compared.

| whole mod, ms per frame | v0.6.3 | now |
|---|---|---|
| quiet, bot A (two runs each) | 2.57, 2.32 | 2.59, 2.44 |
| 7 lycans, A / B | 2.97 / 3.03 | 3.15 / 3.23 |

New: collision 0.05, areas and mech under 0.01 each. Dearest left: the gimmicks' scene searches, 0.3 (about 18 a second, one a frame).

**Found by the full run of 2026-12-24, all fixed (failing test first):**
- Rose's altar opened for the friend with its three slots shut (from the item slots' new `slotend`, never released): it told the altar as a slot too,
  and set it past the step that switches the slots on, before `altar` came. `coop8_gimmicks_is_slot`: the altar is coop8_rose.lua's alone.
- Heisenberg's finale began again in the other game when "ekill" and "edone" came together (about one fight of two): the kill gave him back to
  himself, and "edone" then left him alone as awake. A friend's kill now takes him away at once (`take_away`); `t_mech_gone.py`.
- The Mercenaries: the host leaves a stage and starts the next while a guest's game is on its way to the main menu: the guest stayed at the
  title (5 of 14 runs; in v0.6.0 to v0.6.3 too). The way was noted with `os.clock()` and looked at with the frame's older time in the same
  frame, "now < t" read as too long. `auto_menu_step` reads the clock itself; `t_auto_menu_clock`.
- `t_door_confirm` read the clock twice (a scan falling due in between failed it); `t_marks.py` needs a fresh load (not after `t_press_off.py`).

## Performance (2026-12-22, in v0.5.20)

Bot A, third person, slot 3 in the village, bot B linked, 60 fps, `dev/bottest/profile.py` and `profile_deep.py`:

| | November | Before tonight | Now |
|---|---|---|---|
| Whole mod, per frame | 4.27 ms | 3.54 ms | 2.56 ms |

- The link's files are kept open and written in place (`coopnet_tx.dat`, `coopnet_rx.dat`; the .txt files stay as the
  fallback for an older half): the friend's data also arrives up to 33 ms sooner.
- The props' tree list is checked again an eighth per look; the re-sync of props takes turns (270 ms in one frame before,
  1 ms now).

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
- Found 2026-12-02 (bots; fixed since: the lines go out in one write, `coop8_send_events`; the props' part of it, 270 ms
  in one frame, takes turns since 2026-12-21): answering the friend's hello (joining, rejoining, a CoopNet restart)
  freezes the answering game for about a second. Each re-sync line (184 in the barn save) goes through
  `coop8_send_event`, which rewrites the whole coopnet_ev_out.txt (up to 200 lines) and logs the line: about
  4.5 ms each, all in one frame (bot B: one frame of 1.1 s, 1.3 s after bot A's CoopNet restarted; none in 3
  minutes without a restart, big snapshots or not). The file keeps only the newest 200 lines, so a longer
  re-sync could also lose its first lines if CoopNet doesn't read the file in between.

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

## Parties of up to 4, and Shadows of Rose (v0.6.0)
Designs: docs/superpowers/specs/2026-12-22-four-players-design.md and 2026-12-22-dlc-design.md. Each friend has a slot (1-3; on a guest,
slot 1 is the host); the host alone answers for the world. CoopNet 0.90: a session lists only its own version, so v0.5.20 doesn't see it.
* **Tested with three games** over local links: t_three_start.py (the story from the lobby, 16/16), t_three.py (everyone sees everyone, one host, doors), t_three_fight.py (enemies, somebody leaving).
* **Shadows of Rose, two games:** t_rose_start / items / doors / lobby / prologue, t_ch10_world, t_ch10_fight, t_other_story.
* **Tested with four games** on one PC (2026-12-23, `four.sh` / `four_menu.sh`, COOP8_FOUR=1; the fourth copy: `make_copy2.py`): t_three_start.py
  25/25 (the story from the lobby, everybody in the host's world), t_three.py (all twelve "sees", one host, one friend's item, doors) and
  t_three_fight.py (each lycan run by one game, 83 of 84 looks within 1.5 m, a kill in all four, one leaving: the other three go on), 44-46 fps.
* **Not tested:** Steam links between more than two.
* **From Rose's story straight to the main one (2026-12-22, `t_rose_place.py`):** you stood at Rose's start, 150 m from the save's
  place. Her chapter start leaves the game's start-place marker set (`PlayerUtility.InitialPositionMarker.IsSet`; the main story's
  start uses it up, hers doesn't), and the next load takes a set marker over the save's place. The mod forgets it on arriving at the
  main menu (`coop8_rose_left`) and once her chapter is in play (or the first Restart would start the chapter over): 0.00 m off now. It hit a single player going from one story to the other too, not only a guest.

### Shadows of Rose, walked in two games (after v0.6.0, 2026-12-22)
The castle's story steps, escape countdown (0.1 s apart), mold cores and key items follow. Found and fixed:
* **Mold that spreads when somebody walks into a zone** (app.SpreadMadTerritory) spread only in that player's game: event `mold <key>`, and
  a progress field of the world check (coop8_rose.lua; t_mold_rules, t_rose_mold.py; cores: t_rose_core.py).
* **The three masks' counter** counted only the masks pressed in its own game, so with the masks shared out neither game got to three: each
  game counts the taken ones (coop8_rose_mask_next; t_mask_rules, t_rose_masks.py: one picked up by B, two by A, Three in both).
* **An enemy that never came out in the friend's game.** A spawn point with a delay (em1600: 3.5 s) was bringing its creature out in
  both games; our "espawn" came as the friend's delay ended, the mod asked a second time, and the game dropped the body already in
  hand: the pool never gave it out again, so neither that creature nor the later ones of its kind (the boss's) appeared. A busy point is
  never asked now, first time or again (coop8_enemies_spawn_busy; t_spawn_busy_ask, t_spawn_retry_rules). Not only Rose's: any enemy with
  a delay. And one whose lines from the friend stopped 15 s ago is no longer asked for (coop8_enemies_retry_rule).
* **Rose's power** on an enemy the friend's game runs did nothing in that game: it came on at full speed in both. It claims the enemy
  now, as a hit does (coop8_enemies_power_on, take_for_us; t_rose_power.py, both ways, 0.4 s).
* Castle walk 1000 -> 2100 and the boss's steps: every creature in both games, the third power shard stays for each player.
  Not looked at: the fights played by hand.
* **The altar in the castle's hall** (2026-12-23, after v0.6.1; `t_rose_altar.py` 6/15 before, 17/17 now; rules: `t_altar_rules`). With the
  masks shared out, one player's masks left the friend's altar unfinishable: the placed mask went from both bags, but the friend's altar never
  got it, and each game's story (c10_1_Main 1700) waits for its own altar. The three slots were shared as ordinary props: each press sent the
  friend's camera to the altar and opened their bag, and after two tries the slot was muted as one that changes by itself. Now the slots are
  left out of the props (coop8_gimmicks_shared_name), a zoom or an open bag is never sent for any prop (coop8_gimmicks_state_own), and the
  altar's state is its own event, forward only: `altar <1 open | 2 all in | 3 crystal taken> <masks placed>` (coop8_rose.lua, altar_step). The
  friend's altar opens without the zoom, shows each mask as after a load, and is left alone at a slot they are choosing at. The altar opens by itself
  in both once all three are in; the crystal taken by one moves both on. A friend who comes to the hall later gets it from the re-sync.
  *Kept and saved* (review, the same day; `t_altar_kept`, `t_rose_altar.py` 17/17): the game saves the last state a prop's own marker
  action named (app.PropsSaveStateMarkerAction -> PropsBehaviorTreeSave), not where its tree is. A friend's mask, set past that action, was
  drawn but saved as an empty slot, the mask in nobody's bag: the altar lost for good after a save half way. The states set here are now
  marked too (AddPropsBehaviorTreeMarker). A friend who asks is told what the others told us as well as ours; a friend's word goes with a
  load, a Restart or their world, no longer with a single empty reading of the story. With a friend still on v0.6.1 the altar can't be shared.

* **A prop taken over from a friend is saved that way too** (2026-12-23, after v0.6.1; `t_marks.py`, `t_marks_slots.py`, `t_mark_rules`; which
  props: `snip/_marks.lua`, 55 of the 113 saved ones around the village have such a state). The altar's fault in other props: a lever pulled or
  a gate broken open by the friend stood finished here and was saved as untouched, and the world check, which saw the difference, could not
  put it right (our copy was already in the state it asked for). Now the state is marked for the save as it is set, and when the world check
  asks again. The same for key doors (saved as EndFromSave) and item slots with a scene. Other item slots were right: the game's own steps
  run there. A key door our story hasn't put in place yet no longer swallows the friend's word: it waits.
  Full run on this code, 2026-12-23 11:29: suites A and B 214 PASS, 27 SKIP, 0 FAIL of 241 each; altar 17/17, masks, props 5/5, slots and doors 5/5.
  v0.6.2's package: installer checks 94/94, updated a test copy from v0.6.1, menu and lobby tests 10/10. Three games: fight PASS; four:
  party PASS, fight PASS (once the test no longer picks a lycan that holds a player: the first hit only frees them).

**The lift at the end of 2-1** (`t_elevator.py together | after`, fresh games in 10_2_1). Two faults:
- *A friend who rode up later was stuck for good.* The story step at the top (`c10_2_2_Main` 50) carries the player on to the mansion
  (`apn_WarpElevator`, `app.MovePositionActionParam`, about 2.5 s). With the friend's story further on, ours was pushed from 50 to 100 half a
  second in: the player stayed in the lift and its area went away. Now a step that is carrying our player isn't left before it has
  (`coop8_story_warp_wait`, 12 s at most). It holds for every such step, the main story's too.
- *A lift ran only for the player who pressed the button.* New `coop8_lift.lua`: with both in the car, a press moves both cars (event
  `lift <id> <place>`). Not in it: yours stays for your own ride, so nobody is left behind. Any lift built on
  `app.PropsElevatorControllerParam`; the pressed state lasts one frame, so the press comes from the game's OnSuccessInteract.

**A time orb hit by two players** (`t_mercs_things.py`, `gap=<s>`): the second hit while the orb is breaking (0.6 s after the first, until its effect ends)
started it over and gave its seconds twice. The mod now stops a hit on an orb that has been hit already. Seen in the test, which calls the orb's own
`onInteract`; whether a real shot gets through in that moment isn't known.

**Left behind by the host's next stage** (`t_left_ready`; `t_mercs_stale.py other <s>`): a guest on the way out of their own game when the host leaves
the stage stays Ready. "Playing" is noted every 0.5 s and the note clears Ready; the host's word is read every 0.2 s: one in between lost the
Ready, and the next stage started without the guest (once in 10 runs; that run's logs weren't kept, the gap itself is tested). `keep_ready` now
also holds while the note is still to come (`L.was_playing`).

**Put away when we leave** (`c10_1` 700-750, four em1500; `t_put_away.py`, `t_put_away_rule`): the game puts a place's enemies away when its
player leaves; their points go on saying "out" (`isSpawned`), state None, without a body. With the friend still there, theirs stayed, and
back at the friend's side nothing brought ours out again: the friend was attacked by enemies our game didn't show. Now a point put away
here is asked again (`requestSpawn`, it accepts) once the friend's lines for it have come for 2 s and theirs is within 35 m of our player
(`coop8_enemies_back_rule`): back in 1-4 s, following theirs. Far away it stays put away.

**Differences in the walks that are none**: the lab door (`sm81_170`) and wine shelf at -59,-15,-36 stand in the same place in both games, only
`NowAngle` (-88 / 0) and the shelf's inner step differ; the shutter `sm80_448` is up in both; the grill doors are ajar or shut, unlocked.
**A fight test that fails**: look for other games first. With two RE7 games open (18 GB) `t_three_fight.py` ran at ~22 fps with 3-4.5 s
frames and failed, v0.6.0's code too; with them closed ~70 fps, 84 of 84, PASS (its `pace:` line says which).

**The doll in 2-5's last room** (`c10_2_Boss` 400, em1800; `t_rose_dolls.py`, `t_only_body`): the game has one body of hers and her story
suspends it at one spawn point - never killed, never finished - and brings it out at the next. The friend's stayed at the first for good.
That kind now follows (only she: others with one body, em1600, have a fight of their own at each point): the friend's word for a new spot puts ours back first (`E.free_body`, requestSuspend), a
suspended point isn't "out" (it can be the next again), and only the newest spot is asked for. The host's place counts: if both moved her at
once, or a guest's story runs behind (into the room later, a Restart) and has her at a spot the host's has left, the host keeps its own and
says where; with 3-4 players a guest hears only the host about her (elsewhere itself, it passes a guest's word on). Having followed a
guest's word the host says the spot back, with two players too: two words can cross, and then each had her where the other had been. "Still
coming out" is `get_isSpawned` not yet true (FinishWait with isSpawned true is a doll standing there, not one on her way). Never put back while she holds a player, and a scene's own actor
("..._c102e230_00") is left to each game's scene. Not covered: a scene that wants her in one game while she stands at a friend's spot there
would play without her (not seen in any walk). From `c10_2_Boss` 600 on, one game can have her body as that step's scene actor and the
other at spot 017: both players are in the dark place far away by then, and the story went on to 800 in both.

**All of her chapters walked** (`sweep_rose.sh`, 10_1 -> 10_5, story steps pushed, 2026-12-22): none stuck. The walk goes on by itself from
2-2 to 2-3 and on to 2-5, the last fight of 10_4 and the finale (10_5 -> credits) follow in both games. Seen and left as they are:
- *10_3's last step (`c10_3_Main` 700)* is a scripted walk each player's own body takes (lines A to L, Eveline behind them): a friend whose
  partner got out first plays theirs to the end alone, as the message says. The bots can't finish it by teleports, not with no friend
  connected either (it stops at the same state, 308_01).
- `em4490_SpawnInfo_02` in 10_3 is a story character: each game's own.
- A door ajar in one game and shut in the other, insight markers: looks only.

## Places that take a key item: soft locks (2026-12-23, after v0.6.3)
A key item is in every bag and leaves all of them at one player's use. Where the other game's slot didn't take the use over, that player could
never finish it. Every `app.ItemUseCheckParam` slot of the story was listed (`dev/bottest/slot_list.py`) and used by one of two linked players
through the game's own bag (`t_slot.py`; batches `slots_2_2.sh` .. `slots_2_6.sh`).
* **Broken in v0.6.3:** the four-flask pedestal (one player placing them quickly: "changes by itself", the rest never shared, the friend at 2 of
  4 for good), the fuse of Beneviento's lift, the castle's four mask statues (door open in both, statues not), projector, music box, corpse,
  wash stand, duct. The wells' crank and the windmill's crank door took the friend along into the scene, from wherever they stood.
* **Now** (coop8_gimmicks.lua): a slot's tree names its own ends for the save (`PropsSaveStateMarkerAction`); the end our own player reached, read
  from what the game would save, goes over as `slotend <id> [state]` and is set and marked there. Never backwards, never for a slot nobody
  used; it waits while the friend is in that slot's scene, puzzle or bag, while the area isn't loaded, or their story hasn't switched it on.
  Steps with the game's own player in them (`InteractEventSet`, `InteractStart`) aren't shared. v0.6.3 takes `slotend <id>` (no state) only.
* **The factory's molding machine** makes its part from one of four trees beside it, and waits until the part is taken: the word names the tree
  (`slotend <id> MoldCreateWait+Fsm_ItemGet_00`), both machines make it, either player takes it, both are free again (`t_mold.py`, `mold_run.sh`).
* Rules: `snip/t_slot_event_rules.lua`.

## Supplies are each player's own (2026-12-23, after v0.6.3; the owner's choice)
One world, everybody their own pick-ups: ammo, herbs, scrap and what enemies or crates drop stay in the others' games when one takes theirs
(`own_supplies` in coop8_items.lua, on by default; Settings > Supplies switches back to "one shared world"). Key items still go to all. A guest who
loads the host's world keeps the pick-ups they hadn't taken yet (coop8_hostworld.lua). Drawers and cupboards: one opens it, it is open for all,
each with their own things in it (`drawer` event, coop8_gimmicks.lua; the items come out through `app.ItemSpawnMarker` once it is open).
Tests: `t_own_items.py`, `t_drawer_ammo.py`, `t_drawer_open.py`; rules `t_own_items_rules`, `t_drawer_rules`.

## Enemy hits of two players at once (2026-12-23)
`ehd <id> <damage>` goes just before each `ehp`: what the sender's own player did. The health alone lost one of two hits landing within the way
there and back. Older versions don't know the word and keep the old rule. Rules: `t_hit_sum`, `t_hit_ours`, `t_hurt_rules`.
An enemy taken back from being a copy could stand frozen for good, in a move of its own whose clip had been played over: that move is ended
(`coop8_enemies_move_stale`; one whose own clip was played out: `coop8_enemies_move_over`, a second at its last frame). Each hit of ours is told once,
also while a friend's is still landing, and one that landed just before the friend's word came is told first (`coop8_enemies_tell`). Damage neither
player made (a hazard, a script) goes over as the health alone. An enemy its own game holds alive isn't ended by adding up. Damage the game can't work in is taken off again after 0.4 s (`coop8_enemies_hit_stuck`).

## Heisenberg's fight in the mech (Chapter2_7, 2026-12-23)
Each player drives their own mech against one Heisenberg. Before: the friend's mech wasn't drawn, he froze, one of two cannon hits was lost, and
whoever he didn't throw out sat in their mech for good while the story went on. `coop8_mech.lua`: the friend's mech is drawn under them; at story step
300 the player still in theirs gets out (the game's own order) and stands beside the friend.
* **His health stops** at 9000 (he throws a player out, the fight goes on on foot) and at 1 (his finale kills him); his own code sees to it, damage put on
  by the mod went past it and ended the fight in the middle of it. `coop8_enemies_stop_at` / `_kill_ok` keep to the same stops.
* **His form** (0 mech, 1 on foot, 2 finale) goes by his health only in his own damage code: health set by the mod left it behind and the finale never
  came (`coop8_enemies_form_due` calls his own `FormChange` a second later). He takes no kill: after the finale he is switched off in the other game.
* **Going down in the mech** (owner's question 2026-12-23): the mech has its own health (1500; the first fatal hit leaves it on 1, it heals after 10 s).
  Beaten, it was dead while the game over was refused: the friend got you up in a dead mech, for good. Now the mech is what goes down
  (`coop8_mech_own`, `body()` in coop8_revive.lua): held on 1, guns off, the friend within 9 m for 3 s starts it again with 35 %. Both down: game over
  for both, as everywhere. Test `mech_down.sh`. Moreau's boat has its own health too: sunk, the game over stands (`coop8_mech_boat_lost`).

  **A grab cut off at the hand-over (2026-12-23), any enemy:** an enemy is "in its grab" from the moment it asks for one, before anybody is held.
  Handed to the friend's game right then, its grab here never went on and its AI stayed off for good (Heisenberg stood still, his finale never
  came). Now it isn't handed over once its grab has begun, and one that was, with nobody held for a second, has its grab ended
  (`coop8_enemies_grab_cut`, rules in `t_hurt_rules`). The same without a hand-over, after two seconds: the friend's hit in the middle of the
  blade-lock broke it off for the player only.
* A move ended by the mod: the enemy's goals start afresh with it. A "go there" goal asks for its walk once, as it begins; its walk ended, it
  waited for good. Only `app.ThinkBase`'s own restart: an enemy's also wipes the order and the state its story gave it.
* **Who runs him changes seldom** (`coop8_enemies_may_change`): at most every 20 s, never near his turning point (9000) nor after it; a runner
  who is down or gone still loses him. Each change cut into a move, a grab or an order of his: he stood still for good in 6 of 9 fights.
* **Any other boss changes sides at most every 10 s** (`coop8_enemies_is_boss`: its model, or 8000 health and more). Two players shooting
  Miranda moved her over every 2 s, and each time her attack was cut off. Rose's power still claims at once.
* **Miranda's end is one player's** (`c32e390`, parts 00-06, a paired scene in the game that ran her): she charges a ball of energy and that
  player has to shoot it within 33 s. Missed: they go down, the friend gets them up, and her end (`c32e400`) plays in both games all the
  same. `t_miranda_end.py [miss] [hit]`. (A bot never shoots, and in god mode it stood in part 01 for good: a test's fault, not a soft lock.)
* **Angie** (Chapter2_3, hide and seek at main 1700; `em1370_SpawnInfo_Event_00`): beaten by three stabs through her own prompt, never by
  damage. Each game counted only its own player's stabs (`Em1370Core.<stabbedStatus>`, 1..4), so two players' never added up, and her prompt is up only in
  the game that runs her. Now `estab <id> <count>` goes to the friend and into the re-sync (`coop8_enemies_stab_rule`: only upwards), and she is no "boss"
  for the 10 s side rule, so the nearer player has her, and the prompt, in about 2 s. Test `t_angie.py` 10/10 from fresh games (A, B, A stab; dead in both).
* **Urias in armour** (Chapter3_1): his fight starts as a player walks into the hall (10.9,-66.5,80.5), in each game for its own player; the friend has to
  come through there anyway. Beaten by two players in 61 s, story 800 -> 900 in both (`t_boss.START_AT`).
* **The Executioner** (Rose, `em1600`, Chapter10_1 steps 1120 and 1330): his own health never falls, he is beaten by breaking his three cores
  (`Em1600CoreController.CoreList`). Each game knew only its own player's hits on them, and they opened only where he runs. `coop8_cores.lua`: `ecore` / `eopen`,
  the friend's core opens too, a core broken in one game breaks in the other. Rules `t_core_rules`; test `t_exec.py [1120|1330]`.
* **Rose's last boss** (`em1900`, Chapter10_4): the hit that would kill her starts her finale in the game it lands in, and only that game's Rose gets the
  power to answer it. The other game could take her over in the middle: nobody could answer, a soft lock. Now the finale stays where it began (`efinal`,
  `coop8_enemies_finale_side`). To answer: the big pillar as she charges, then, once she is down, the power aimed and held on her; her end plays in both
  and main goes 100 -> 200. Not answered in about 16 s: game over for both (`coop8_revive_final`, `coop8_revive_ask_over`). Test `t_eveline.py [miss] [A|B]`.
* Where the Executioner fights: at 1120 and 1330 he only hunts (`em1600_SpawnInfo_00`, `_01#3`), breaking his cores there moves no story. His real fight is
  `c10_1_EnemySet_08/em1600_SpawnInfo_Boss` (main 2100, own flow `c10_1_Boss` 100 to 500, then 2200): there a broken core sends the story on. His arena
  loads only on the way through the escape: jumped to by script, both players fall through the world and he is judged out of reach (`exec_boss.sh` walks there).
* Only a height of about -100 is the parked enemies' place (`coop8_enemies_pool`); the Executioner's arena lies at -179 and counted as parked, so each game
  ran an Executioner of its own (bots 2026-12-24).
* With one game running him, a broken core sent the story on twice (the friend's step, then our own core): a step was left out and the fight had no end. A
  second send for the same core is skipped (`coop8_cores_step`). `exec_boss4.sh`: 8/8, steps 100-500 in both, main 2200, nothing pushed by the test.
* **His warp needs a floor** (2026-12-30): `WarpAttack` hides him, then looks every frame for a place at a player's side with a floor under it, for as long as it
  takes. In the tests he stayed away for minutes: they jump to the scene from the prison, and the arena (`st21_140_BossArea`) is only loaded from the main hall
  and its neighbours (`EnvSceneManager.LinkRoomReference`, `snip/_roomlinks.lua`), where a walking player stands by then. No fault of the mod.
* **Moved to a friend for their scene, 8 s in nothing** (2026-12-30): the friend's room is asked for only beside the friend, and that was read from their body, which is
  hidden in a scene. So the room never came, the scene waited its 8 s for ground and then played without its room. Their game's word on where they are counts now
  (`coop8_areas_beside`, `t_area_rules`). `exec_apart.sh` (one in the main hall, one down in the prison): room there in 2 s, scene in step, fight 8/8.
* **Review before v0.8.5** (2026-12-30), three faults, each with a rule test: a friend's lift press took our own dead one's place, which was then dropped
  (`coop8_lift_hold`); the 5 s after which a taken control is given back began anew at every look (`coop8_story_lock_note`); a bomb thrown after a friend
  came back could stay unseen (`coop8_blast_kept`).
* **An attack left over from a change of who runs it** (2026-12-30): Rose's last boss hung at 1 health, still in an attack whose clip loops and that only its old
  game would have ended. `coop8_enemies_move_long`: an attack of em1900 or em1320 taken over in the middle, on for 10 s more without a metre moved, is ended.
  Those two only: other bosses have long moves of their own (the Executioner's 30 s `Warp`, the baby's search). `t_move_long`, `t_eveline.py`.
* An enemy left "in a grab" (`PlayingGrappleSelfList` never emptied; `forceEndGrapple` throws) stood frozen for good: after two tries the list is cleared
  (`coop8_enemies_cut_forget`).
* Parts of the map the story loads (`coop8_areas.lua`, event `afold`): asked for by zones only a player's own walk sets off; the friend's request is
  followed at once, an unload only when our player is no longer near that friend. Rules: `t_area_rules.lua`. Live (`area_story.sh`, 4 stretches of Chapter 2_1): the same parts loaded in both games each time.
* The room beside a friend (`coop8_areas.lua`, event `aroom`): "Go to my friend" or joining somebody far away could leave the player in an empty white room for good. The game takes the room from the ground under the player (`app.EnvSceneManager` follows `app.MoveController.GroundObject`): in a place that isn't loaded there is no ground, so the old room's name stays and nothing loads. A friend standing on ground says their room; a player with no ground within 8 m of them asks for it (`requestOverrideCurrentRoom`) and hands back 1 s after it is there. `t_goto_far.py`: 5/8 before (12 s in the void), 9/9 after (there within 2 s; the friend's own room untouched).
* **Lady Dimitrescu's last form (em1230) couldn't be beaten by two players** (2026-12-24, `dragon_run.sh`, `dragon_fight.py`): her fight goes by zones on the
  tower (Em1230Battle1Zone..5Zone: the stairs, the walk round, the top), each heard only by its own game. Run by the game of the player still on the stairs,
  she did nothing to the one already up: now the player who is furthest has her ("epart"). Round the tower she has a count of her own (corridorHealth, twice
  2000) and each step lifts her health (setHealthLimit: 7000 as she flies up, 3350 as she climbs): each game counted for itself, so a change of sides put
  her back and she was at 0 health before she broke the tower; both games took her for dead there and fought on apart. Her step, count and health now go
  along, from the flight on she stays where she is, and the mod's damage leaves her 1 till she may die (isEnableDie). The shutter behind the first player in
  is each player's own. Fought to the end by the bots: corridor, tower, climb, top, death, the same scene in both.
* **A review of that (2026-12-24)** found, fixed (rules in t_hurt_rules, t_part_restart; replayed: `results/night/n1`): level in the tower, the game where she
  broke it runs her (`part_rank`); a word from a friend further back (their Restart, a fight begun again) isn't taken over (`coop8_enemies_part_behind`), and
  "eworld" takes back how far they were; "epart" also carries `isEnableDie` (else the copy's player could never land the last hit); a game on its game over
  screen says nothing of her any more, so whoever stands gets her; a hit of ours not told yet isn't healed away.
* **The friend's body in scenes**: hidden in any scene that has our own player, also one that can't be skipped (the truck, the handcuff machine):
  `coop8_scene_ours` (`t_truck.py` 7/7, `t_press_off.py scenes`). The story steps waiting for one scene share one wait (`coop8_story_scene_since`).
* **Walked with two bots, nothing stuck** (2026-12-24, `results/soft/walk_*`, `results/night/rose`): Chapter2_2 (to the handcuffs), 2_3, 2_4, 2_5, 2_6; Rose's
  10_1, 10_2_1..5, 10_3, 10_4 (the walk moves the story on itself where a step waits for hands; 10_5 is the epilogue, nothing to walk). The Duke is each
  game's own: out for a player as soon as they are near his place. Bosses again after the review: Eveline answered 7/7 and missed 5/5, Executioner 12/12.
* **The rest of the main story walked** (2026-12-24, day): Chapter1, 2_1, 2_7, 3_1 and 3_2 to the epilogue in both games. A walk must not push the story on in
  the middle of a scene (`WALK_ARGS=--no-push-in-scene SCENE_WAIT=300`): one such push hung a game for good in the engine's own scene code (handcuff chase, 9 s
  after the push; the same step passes without it), another left one game behind at the ending. Each walk starts from fresh games.
* **The stronghold** (v0.6.5, 2026-12-24, evening; it is no chapter of its own: the hub's strand `c02_6_SideAdvBranchCastle` in Chapter2_6, not Chapter2_8 as written here
  before; what 2_8 is isn't known, a jump there ends at the main menu with no story). Gone through by two bots from its gate to its end: a lever each, the double
  door (its event takes the player through: each opens it for themselves, the friend sees it swing only at the end), the lycans, the zip line, the way down, Urias
  beaten by both, one player alone setting the last steps off with the friend 77 m away (brought to the scene), the flask, Heisenberg's TV, the gate, the last step.
  **Found and fixed:** the friend's TV stayed lit at `MessageStart` for good. A "#P" state now takes the friend's `End` also when ours leads nowhere by itself
  (`coop8_gimmicks_p_carry`'s third, `leads_nowhere`; `t_tree_key`). `fort_all.sh <folder>` runs it all (~9 min), `x 500 fight under` its second half.
  Seen only in part: the hall's waves A-G (the bots go from trigger to trigger). `t_phases.play_out` passed a boss that wasn't there (0 rounds); it fails now.
* **The prologue held the friend's story by Rose's crib**: her sleep (`c10e050_01/02`, in turns for good) runs as a scene but leaves the player free, and the
  host's steps waited for its end: no dinner, no village for a friend standing there. A scene that can't be skipped and hasn't our player in it holds nothing
  after 3 s (`coop8_story_scene_free`; only the running scene's own `canEventSkip` is right, asked by name it says the wrong thing). `t_crib.py` 6/6.
* **A cutscene started while the friend is far off** (the first house, seen by the owner): the scene is loaded everywhere, the place it plays in is not; the
  friend's curtain, table and roof stood still and nothing broke. Over 15 m away our player now goes to the friend first and the scene (and the story step that
  starts it) waits till they stand there: ground under them and 1 s, 8 s at most (a story step 11 s; `coop8_story_scene_near`, `coop8_story_step_scene_wait`). `house_look.sh <folder> 40 far`.
  After a review: only while the friend is still in that scene, never out of the mech or a boat or while down (`coop8_story_scene_far`); no friend's scene while our
  own cuffs are on (`coop8_story_scene_ready`); the wait counts from when we stand there and are free; the prologue's crib scenes are each player's own
  (`coop8_story_scene_mine`). `t_scene_rule`.
* **Checked on the final code** (2026-12-24, 16:06-17:20): suites A 232 / B 230 of 257, no failures (the rest skipped); mech, supplies, marks, host's world, altar, masks,
  The Mercenaries and three players pass; the house with the friend 40 m off (both), `t_crib.py` 6/6, the truck driven out by both. `t_marks.py` failed 4/5 in all three
  full runs of that day by its own fault: a slid stone stands half a metre off in the other game and was looked for by its exact place (now within 2 m: 5/5).
* **Moreau's windmill**: a state with a space in its name was never found in the other game (`coop8_gimmicks_state_here`). The floor display in the factory's
  lift (`sm80_228_Ev_02_Set`) is each game's own, like the car.
* **The end of the handcuff chase** (castle side, 2026-12-24): the machine that cuts the cuffs (`sm80_365_RollerTrap_00_Game`) was shared like a prop: the friend's
  started ours while we were still in the tunnels, the cutting took our player where they stood, and the machine was used up. Each player's own now. Played by
  itself in one game (cuffs off, story caught up), then the other in the same corner with the friend standing in it: no pushing (`snip/_trap.lua`).
* **The truck out of the burning barn was a soft lock for the slower player** (`c21e400_01`, a scene you play in): 20 s after the friend had driven out, our
  story was moved on to theirs, and with its step gone the truck didn't take the pedal any more. The friend's step now waits till our player has driven out
  (`coop8_story_scene_wait`); any other scene that can't be skipped gets 120 s, not 20. `truck.sh` / `t_truck.py` (real keys).
* A friend's scene that had to wait here for minutes played in the wrong place, out of order (two of the cult house's 11 and 8 minutes late): not played any
  more after 60 s if a later one waits too, or after 180 s (`coop8_story_scene_stale`).
* Second review of 2026-12-24 (the shared areas and rooms), fixed: the chapter in their messages was never known in a game that had loaded a save, so nothing
  was shared; what our own story asked for was remembered over a Restart; a part put away on the friend's word still counted as ours; messages from the first
  player in a new chapter were lost for the second (kept now); with 3-4 players a guest wasn't told another guest's room (nor who carries Rose: never since that was
  written, `coop8_carry.lua` loads before the table it writes to). Also: whoever waited over 10 s on Rose's last game over screen counted as back in the fight, and
  one enemy's cut-off grab could take the place of another's.
* Review of 2026-12-24, fixed: a game over after both were down was asked for a second time right after the Restart (it now belongs to the body that was to
  die: `coop8_revive_death_over`); the first game's word on whose finale it is stands while it is repeated (`coop8_enemies_finale_heard`, `_holds`), and a game
  on its game over screen says nothing more of the old fight (`E.over_here`); with 3-4 players only the death of the one whose finale it is ends it for those
  watching (`coop8_revive_final_told`), and a boss handed from one guest to another counts as a change of sides too.
* Review of 2026-12-23, fixed: the friend's damage waits while the bag or the pause menu is open (`coop8_enemies_hold_times`; it landed twice);
  only a player, their mech or weapon counts as our hit (`coop8_enemies_hit_ours`; a hazard goes off in both games); a friend who comes back on
  foot says so (`coop8_mech_hello`); a real death in the mech is made sure of, or its guns come back (`coop8_revive_kill_again`); no push by a
  friend while a menu is open; a friend's key use waits for its place for as long as the world lasts (was 30 minutes); own pick-ups from places
  the host has never been stay taken.
* With 3-4 players one hit counts once, whatever order the words of two friends come in (2026-12-27; known since 2026-12-23): B's health already
  had C's hit in it and came before C's own word, so C's hit was taken off twice. Each game numbers its hits and says whose it had heard (`ehn`,
  only with 3 or 4 players); a word that knows of a hit not heard here waits for it, 1 s at most, and a hit that comes after that isn't taken off
  again. A boss counted by hits alone (Lady Dimitrescu's last form)
  and a health told without a hit (a join) never wait. A friend with an older version is as before. Rules: `t_hit_order` (400 fights in random order; without the wait 103 end wrong);
  live with three and four games `t_three_hits.py` (one friend's words held back 0.8 s: v0.8.0 ends 24 apart, now the same).
* A move is ended half a second after an enemy is taken back, never at that moment: its AI, just switched on, missed it (`coop8_enemies_move_grace`).
* Test: `mech_all.sh` (fresh games, `mech_run.py out`, `t_mech.py`, `t_mech_end.py`: his finale, the story at 350 in both); rules `t_mech_rules`, `t_hit_sum`.

## The Mercenaries together (v0.6.0)
`coop8_mercs.lua`, design in docs/superpowers/specs/2026-12-22-mercenaries-design.md. One shared run for up to 4: started from the lobby,
next area when everybody is at the shop's exit, one clock (the host's), one score, a goal reached by one moves all, pick-ups while the
clock runs, over when all are down or time is up, Restart / Quit the host's, a guest's Quit their own. Money, purchases, abilities own.
* **Tested with two games:** all 12 stages from the first shop to the stage's result (t_mercs_whole.py; the ten after the first two by
  `sweep_mercs.sh`, 2026-12-22: 0 fails, started in memory, nothing unlocked), start / Back /
  not ready / no expansion (t_mercs_start, t_mercs_follow), down, all down, time up, restart, quit (t_mercs_end), orbs (t_mercs_things),
  menus open (t_mercs_menus), money and doors (t_mercs_own). **With three:** t_mercs_three.py, all of The Village
  (28/28 again 2026-12-23). **With four** (`four_mercs.sh start whole leave`, 2026-12-23): all of The Village, start to the stage's result,
  restart and one leaving, 20/21; the miss is one look at the clocks 3 s after a load (1.3 s apart; 0.10 s when read at one moment later).
  Waiting at the exit, a pause-menu restart and one getting three others up passed in the longer run.
* **Four games on one PC run it over:** in four other runs a game stopped while an area loaded. Each time the graphics device was lost first
  ("Present failed: -7785fffb", 0x887A0005), then the game's drawing code read a resource that was never made (re8+0x4bcdef4 three times, once
  +0x4bd00b6); no mod code on the stack. One of them was a party of three with the fourth game only standing at the menu, and three games alone
  pass: it goes with the fourth game on the PC. Why the device was lost isn't known (the card reads full, 15.9 of 16 GB, with three games too).
  Dumps: ref/crashes/*mercs4*. `snip/_lowtex.lua` (used by the four-game starts) gives back 0.9 GB a game.
* **Not tested:** two real PCs over Steam, playing as Heisenberg or Lady
  Dimitrescu (not unlocked in the owner's save; their bodies are only seen in the lobby), real fighting for a whole stage (the tests finish areas by script).

## A lobby per game mode (v0.6.0)
`What to play` in the co-op lobby: Story, Shadows of Rose or The Mercenaries; design in docs/superpowers/specs/2026-12-22-mode-lobbies-design.md.
The choice goes to everybody as the session's `game` data (CoopNet.cs). The Mercenaries: stage and characters from what is unlocked
(remembered in `coop8_mercs.json`, never written to the save), start straight into the stage. Rose: everybody appears as Rose.
Armed poses there (KITS in coop8_stage.lua), Lady Dimitrescu's own idle, Heisenberg at his own height in the mode (`real` in COOP8_LOOKS).
A guest pulled out of their story for a stage the host leaves again stays Ready and goes with the host's next start.
Test run 2026-12-22: m_all.sh (every t_mercs_*), t_mercs_three.py 28/28, v0.6.0's full suites 201 + 200 of 228, the one failure a test's (its friend bot stood in the camera)
(t_look_list, t_ghost_close); not run: menu_suite.py B keys (the PC was in use).
In a stage a friend's Lady Dimitrescu still moves with the shared player clips: her claws may cut through her dress there.
* **Tests:** snip/t_stage_mode_looks.lua (poses, weapons, heights), snip/t_lobby_modes.lua, t_mercs_lobby.py (two games: the guest is Chris, no character screen), t_lobby_scene.py (screen, bodies, names).

## Five ideas from another co-op mod (2026-12-26, not released yet)
What claybtv's RE4 mod 1.1 has that we hadn't (dev/re8_coop_map/other_mods.md; ideas only, our own code).
* **Enemy strength** (coop8_tough.lua; host's setting, **Tougher by default** (owner, 2026-12-26): x1.5 / 2 / 2.5 for 2 / 3 / 4 players in
  the same chapter, alone x1; a setting already picked is kept): what a hit does is changed where the game works it out, never an
  enemy's health number. The host's hidden rank (RankManager) goes to everyone, always. Tests: t_tough_rules, t_tough_menu, t_tough.py.
* **The Mercenaries' results** (coop8_results.lua): each player's kills and points under the team's score. t_results_rules, t_mercs_results.py.
* **Skip cutscenes: Anyone / Everyone agrees** (coop8_vote.lua; host's setting, Anyone by default). t_vote_rules, t_vote_menu, t_vote.py.
* **Room codes** (CoopNet.cs "host code" / "find <code>", a Steam lobby of the invisible type): t_lobby_code, cstest, t_code_steam.py.
* **The chapter's picture in the lobby**: the game's save points each name one of its loading pictures (SaveDetailData.Unit.AsyncName);
  the last one per story is kept in reframework/data/coop8_place.json and goes to the lobby as "place". Loaded from the player's own game,
  Shadows of Rose's only when they own it. t_place_rules, t_place_live.py.
* **Independent review, 11 findings, fixed the same day** (t_review_1226, t_code_join, and more in the rule tests): a joiner's vote wasn't sent; a yes or a
  late "skip" carried into the next scene (a vote names its scene now); friends in another chapter counted for the vote and the strength
  (coop8_friends_near); one kill could count for two players (coop8_results_heard); the hidden rank went into another story's manager; the
  Executioner's cores ignored the strength (t_exec.py with TOUGH=1); joining by code left the search page open; the lobby picture could go under the
  wrong chapter; a friend's kill made while our bag was open counted as ours. Moreau's walls stay as they are: scenery, not enemies.
* **Checked with the strength on** (2026-12-26): one cannon shell on Heisenberg does 4000 / 2667 / 2000 (Normal / Tougher / Much tougher), the same in
  both games (t_tough_mech.py); the Executioner, the dragon form, Urias, Miranda and Heisenberg can all be beaten on Much tougher (tough_bosses.sh). A
  player held in a grab takes no other hits: the game's own rule, not the setting.
* **The menus' pages must fit** (same day): the pause menu draws 6 rows, the main menu 7, and lines after that are left out without a word. The two
  new settings made the pause menu's Settings 10 lines (v0.6.5's 8 already lost Your character and Back). It is Game rules / On screen / Your character
  / Back now. The main menu's page after a failed join, while linked, lost Back too (the World check line gives way). t_page_fits opens every page of both.
* **The pause menu's mouse, two faults, both likely in v0.6.5 too** (2026-12-26). The wheel past a page's last line slid the rows up one for good (ItemMax
  left at 6 under a shorter page, the main menu's fault of 2026-12-21): both counts are the page's now, six again on the game's list only (six and back in
  every setup put the cursor on the first row each frame). And a page opened by a click took the row above the clicked one for the clicked one:
  setCursorIndex + setSelectedIndex scrolls the list and back, and the pointer's rows stay wrong after it; selectItem, the pointer's own way, does not
  (t_pm_pointer.py 0 pages of 3 -> 4/4 with real clicks; t_pm_slide.py 3/3; t_pausemenu_input.py 8/8). The main menu has neither (t_mm_pointer.py 3/3).
* **Tougher without a setting, in a fight** (t_tough.py, 2026-12-26): both games on Tougher, either player's hit does 0.67 of a normal one, the same health in
  both; enemies hit us 1.25 times as hard on Much tougher only. (The hidden difficulty falls while a test hurts us: t_tough.py holds it.)
* **Full run on the finished code** (2026-12-26, night3.sh, 1 h 01, Tougher as the default; script hashes the same before and after): suites A 241 PASS, 25 SKIP,
  B 239 PASS, 27 SKIP of 266 each, 0 FAIL; Heisenberg's mech, item slots, the host's world, the cutter gate, the mask altar, The Mercenaries, Rose's lobby and three
  players all passed; no new crash dump, saves unchanged. (The run before it, on the older menu lines, had two failures, both tests that named the old lines.)
* **v0.7.0's real package** in copies A and B (pkg_smoke.py, 2026-12-26): 36 scripts as packaged, main menu suite 10/10, co-op at slot 3 with save marks 5/5,
  Tougher without a setting 11/11, the vote 13/13, no new crash dump, saves unchanged. Installers 38/38, 29/29, 27/27.
* **Not tested:** joining by code from another Steam account (all test games share one), a vote with 3 or 4 players, a real key press on the skip.

## Split screen: two players on one PC (v0.8.0, 2026-12-26)
Player 1 adds player 2 from the co-op lobby (Host a session > Split screen, or "Add a player on this PC" in a lobby). Player 1 stays in their own game;
player 2 plays a second copy of it, and both play over a link inside the PC. `coop8_split.lua` runs it from player 1's game (`S.lobby`), the plugin
starts the hidden helper `reframework/village-coop/split-screen.ps1`, and that makes the copy, opens and closes it and places the windows.
* **The copy:** one folder beside the game, big files as hard links (almost no space), small settings files and the mod's notes its own.
* **Split only while they play** (owner 2026-12-26: "I don't think cutscenes or the main menu ... should be split screen just when actual gameplay is
  happening", pause menus stay separate). Ten times a second each game says where it stands (`coop8_split_at`: play, scene, menu, load, ask), as "scr" in
  its member data; player 1's decides (`coop8_split_screen`: 0 split, 1 or 2 that game whole), and the helper sizes that game to the monitor and puts it
  over the other. What a game can't tell counts as play, so it is on the screen. A resize costs the game 0.2 to 0.3 s once.
  A game that isn't on the screen doesn't hear its player (`coop8_split_deaf`). Player 2's then goes past the title, picks Ready and leaves the loading
  screen by itself (`by_itself`); a question it has of its own gets the whole screen. "Player 2's character" shows their lobby until their Ready.
  With one picture, player 1's Skip counts for both, whatever the vote setting. One monitor each: none of this ("scr" says 3).
  A new game's opening is a film, not an event: app.MovieManagerApp.get_IsPlayingFullScreenMovie says so (in play already then).
  After The Mercenaries the game opens its Bonuses list in both games: player 2's closes by itself (the pad's "back" answered in isInputRequested).
  Nobody waits unseen (review 2026-12-26): player 2 left at the menu while player 1 plays gets their half ("wait": 8 s with nothing under way, at once
  after they played), a question there too; player 1 takes the whole screen back with Esc or B; a failed "Bring player 2 back" keeps their seat.
* **Saves:** player 1 plays on their own saves. Player 2's game saves only in `win64_save_split2`; a write anywhere else is refused, also when the copy is
  opened by hand. The game lists only saves Steam knows, so the helper registers the copied files. A save that is only lying in the folder isn't shown.
* **Player 1's game gives way and gets everything back:** window, full screen, HDR, frame rate and Lighter graphics are noted in
  `coop8_split_before.txt` first, and put back on Remove, when player 2's game is gone, and at the next start after a crash or a kill.
* **The monitor's size is asked again all the time:** a game in full screen at another size than the desktop's gives the monitor that size until it's in
  a window. Measured once in that moment, both games got a corner of the screen (900x1600 of 1440x2560, 2026-12-27). `Update-Places` in
  `split-screen.ps1` works the places out again when a monitor changes, on the monitor player 1's game was on when player 2 was added.
* **Notes between game and helper:** `coop8_split_want.txt` (what player 1 wants, with an id) and `coop8_split_helper.txt` (how far it is). A helper that
  is killed is started again and takes over; player 1's game gone for 10 s closes player 2's.
* **Player 2's window is left alone until the mod's scripts run in it.** Taken out of its frame and resized before the game's first picture, the game
  crashed every time about 5 s in (4 of 4; left alone, 0 of 3). A crash is noticed by the game's own CrashReport.exe, and the stopped game is ended.
* **Controllers:** the engine merges all pads; `HIDPadManager.doUpdate` is fed the player's own one afterwards. Player 1's game decides who has which.
* **Link and lobby:** a "local" mode in the plugin (127.0.0.1, ports 27790 + player); player 1 hosts, player 2 joins by itself, also after a restart.
  Not together with friends online yet: the Steam session is left when player 2 is added.
* **Sound:** music and voices from player 1's game, effects from both. The game gives the engine its volumes anew every frame (`WwiseManagerApp.
  updateSoundOption`), so ours go in right after it; the player's options are never touched. Measured with Windows' own meter (t_split_sound.py).
* **Tests:** rule tests t_split_rules, t_split_pads_rules, t_split_lobby; t_split_link.py, t_split_live.py, t_split_picture.py, t_split_pads.py,
  t_split_sound.py, t_split_game.py (fresh_split.sh, split_on.py); dev/test_splitscreen.py for the helper; split_pack.py + t_split_add.py run the real
  package in a game folder of its own (C:/RE8-split-test; it needs steam_appid.txt, or Steam opens the installed game instead).
* **Only a person can test:** two real controllers, keyboard plus controller, unplugging one, vibration.
* **Found with it, in v0.6.0 to v0.7.0 too: Shadows of Rose started from the co-op lobby began the main story** (Ethan's house, as Ethan, in both
  games). The lobby's castle hall switches the story's chapters on, and they stayed on for her start; a bonus gets them off now, as the menu has them
  (coop8_lobbyscene.lua; t_lobby_rose.py, t_split_game.py rose). The older test started her story without the hall loaded, so it passed.
* **Found with it, online too: a friend who only ever played as a guest couldn't follow the host's Continue** ("you have no save to continue", left at
  the menu). The game's menu offers Continue only with an autosave, and a guest's co-op saves go to a player's slot. Load Game with a used slot of the
  main story counts now, and the load is always aimed at a slot then (coop8_lobby_saved, aim_own; t_nosave_start.lua, t_coopsave_menu.lua, and
  split screen's own two games).
  **Real package, 2026-12-27** (dev/bottest/whole_chain.sh, the installed copy, normal saves identical after each round): added, picked, a question
  of player 2's, removed, added again; New Game, Continue, The Mercenaries and Shadows of Rose (19/19 and 19/19); player 2 at the menu while player 1
  plays, dropped out, brought back and removed in play. Stand-in controllers only; no real ones, no real players yet.
  Test traps: t_split_game.py "continue" needs "new" before it on the test copies (player 2's menu still offers a save it drew before the saves
  were hidden); the inputs can't be changed while split screen is on (the lobby doesn't offer it), so t_split_pads.py calls coop8_split_begin.

## Before the next playtest (bots, 2026-12-27; in v0.8.2)

* **A joining player's own hits were lost.** For the ~12 s of a join only words on a list go out (coop8_join_allows), and the hits its player landed on
  an enemy weren't on it: the enemy's health was put back to the host's. They go out now while our own player's hit is being told and only once the
  guest is in this host's own world and in the host's chapter (coop8_join_our_hit, in_hosts_world; `borrowed` alone also holds in another chapter and in
  another host's game: review). `t_join_hits.lua` (rule test, 33 checks, failed first) and in a real fight: `dragon3.sh`.
* **Three and four players** (`t_party.py vote tough`): the skip vote is counted alike in every game, the last vote skips, a player who isn't watching
  doesn't hold it up; Tougher's share of the damage is right for 3 and 4 and the enemy's health is the same everywhere. All pass.
* **Lady Dimitrescu's dragon form with three** (`dragon3.sh`, ~14 min): the third player joins into the fight, a hit during the join counts, she dies in
  all three games and the story goes on in all three. 15/15 and 5/5.
* **A friend in the short chapter before the last one was taken out of it** (Chapter3_122, `c03_122_Main`, scenes c32e000 and c32e101; between Chris's
  chapter and the last). It had no name here (coop8_flow_chapter said "Chapter3", never loaded, so coop8_current_chapter gave nil): when the host was
  first in Chapter3_2, its scene c32e103_10 pulled the friend 106 m off, onto a map that wasn't loaded there. It has its name, place (301.5) and scenes
  now. `t_ch3122_names.lua` (21 checks, failed first), `two_ch3122.sh <folder> lead` in two games: taken out once before, never after; both reach the last chapter.
* **The hammer, the arrow, the gun, the curtain and the ceiling (the owner, watching the replay) were the replay's fault, not the mod's**: a scene
  plays without its things when its place isn't loaded. route_walk.py warped a player to 0 0 0 (a story node without a place) right before the barn's last scene, and
  started the first house's from 40 m off. Standing there, as in play, all of them are there in both games; from 0 0 0 the hammer and the arrow are gone, as
  seen (`two_scenes.sh <folder> near|far|zero`, pictures and mesh lists). A friend far off is brought to the one who starts the scene, as designed.
* **The whole main story replayed by two games** (`full_walk.sh`, ten chapters, 2 h 30): no crash, no step where the two stay apart but the one above. What still
  differs is what pushing steps leaves out (a door ajar, the doll bench's blood, animals in one house), the same as on 2026-12-24.
* **Shadows of Rose replayed by two games**, its eight chapter parts: no step stuck, no crash (Chapter10_1 ran into the walk's 9 minutes after 39 steps, as before).
* **The armoury's daughter** (em1261_Spawn_Witch_04) beaten by both, `t_armoury.py` 14/14: warm, she takes nothing (the game's rule: `app.WitchColdArea`); the wall
  (sm83_227_Wall_00_Break) blown in the game that does not run her comes down in the other ("gbroken"), the cold gets in, she freezes to death in both.
* **The library's daughter stays unchecked** (`t_library.py`, `lib_step.py`): from the owner's castle save, with the room loaded and both standing in it, her story line
  (c02_2_Sub_LibraryBattle) goes 100 to 1000 in both games together, but she never comes out. The skylight there (sm80_415_Skylight_00_OpenClose) is her cold zone's prop. Needs somebody playing up to her.
* **The full run on the final code** (`night3.sh`, `results/night_082`): everything passes but `t_mech_down.py`, once (5/11): player 1's whole game stood still (nobody took damage, the friend's
  body stayed at its old place), cause unknown, its log overwritten by the next start. Ten repeats with fresh games: 13/13 each. night3.sh keeps the games' logs of a failed part now.
* Lady Dimitrescu's last form with three players again on the final code: `dragon3.sh` 15/15 and 5/5.
* Test traps: a guest takes the world only from its *friend 1* (over Steam always the host; test copy C needs COOP8_HOST_B=1 to have that); scripted hits
  (addManualDamage) share one slot per enemy, so two in the same moment overwrite each other in their own game: that is the test, not the mod.

## The last hunt before the playtest (bots, 2026-12-28; after v0.8.2)

* **Fixed: a minimised window stopped that player's whole world** while the friend's went on (enemies they run stand still for the friend too). Alt+Tab out of
  exclusive full screen minimises as well. app.GUISupport.update asks UserServiceManager.get_isNecessaryPauseOnBackground and raises the System pause (bit 0x100);
  with a friend linked the answer is no now (coop8_pausemenu.lua). The other System pauses (a failed save, a load) don't ask it and stay. `t_minimize.py` failed 2/4
  before, 6/6 now, and alone the game still pauses; `t_minimize_seen.py` 3/3: the minimised player is still seen where they are. Losing the focus without being
  minimised and the Steam overlay's flag never paused (`t_focus_pause.py`, `t_overlay.py`). It looks like the freeze of the mech fight on 12-27; that it was that is not shown.
* **The first lycan siege, again and again** (`siege_soak.sh`): six rounds with fresh games, 416 kills; 850 times an enemy brought out and 243 killed on the other game's word: no crash,
  no script error. The friend's four crashes (v0.5.2 - v0.5.17) were on REFramework nightly-01433; v0.5.20 on ships nightly-01480, which no longer frees objects early. Not proof.
* **The mech fight** (`mech_soak.sh`): eight rounds with fresh games, 13/13 each.
* The under-water pace is set on the copy the game uses (a player set up only once kept the game's 0.5); a player set up twice, as every load tried does, had 0.35 in v0.8.2 already.
* **Between the village's areas** (`t_doorway.py`, `t_lift_area.py`, `lift_back.py`, `ff_last.py`; `ref/tools/pakfind.py` read the places from the game's
  data): there are only two doorways one walks through, 2_1 -> 2_2 and 2_2 -> 2_6 (12/12: the host through first, then the guest). The hub's others are
  lifts: House Beneviento's up (together and one after the other), the reservoir's down and up, and the factory's to 2_7, which the story starts itself.
* **A soft lock in the reservoir's lift, fixed**: the lever in the car was shared like any prop, and its state "Event_Up" is a scene that takes the player
  (app.InteractEventSet). The friend's took ours to the lever and held them there; our car left without them and the game waited for good with no chapter
  loaded (2 of 3 rides up with the host pulling about 15 s after arriving). A state that takes the player is only its own player's now
  (`coop8_gimmicks_takes_player`, `t_state_takes`); the state it ends in still comes over. After it 7 of 7 rides, whoever pulls. In all kept logs only the
  lever, a can (sm83_249) and the first lycan house's stairs (covered before by "#P") were ever sent such a state.
* **A friend standing still in a lift was drawn at the bottom of the shaft** (Beneviento's, 5 of 5 when the one riding second had been in the car before):
  in re.on_frame, after the drawing, the game gives an old place for a player who stands still in a moving car, till they move. Our place is
  read before the drawing now (`coop8_ghost_own_place`, `t_own_place`).
* A button pressed by script for the floor a car already stands at jams Beneviento's lift. Not checked with a real press.
* **The factory's lift standing still is the game's own**: before the story powers it (c02_5_Main 2200) it does the same with nobody linked.
* **The doll in 2-5 at two spots for good, fixed**: the host answers a guest's wrong word at most once a second, and one that fell in that second was never
  made up for; or an older request in the game's queue brought her out where nobody had been told. The host now says so by itself whenever she is out
  elsewhere than it last said (`E.tell_late`, `t_body_tell`, `t_doll_storm.py`: 11 rounds, no failure, 2 of them with nothing judged; before, 5 of 8 failed, 4 of those by the test's own bad request).
* **The pace under water read 0 while the player is set up** and was kept as the game's own value: a 0 is left alone now (`t_pace_zero`).
* **The one fault left in the doll's test was the test's own** (2026-12-29): it stopped looking after 16 s while she was moved twice in a row; it looks
  on while spots still change now. (Asking for a spot she stands at loses her body for good: the tests don't any more. `t_rose_dolls.py rec` keeps a recording.)
* **A review of these changes found that the fix above named her old spot too** (2026-12-29, never released): the host had just taken a guest's word, the old
  spot still had her for a frame or two, and was said 8 ms after the new one; the guest took its own back there for 1 to 3 s. `doll_words.py` counts it in
  the logs: 34 times in 56. While another spot is being asked (20 s at most) nothing is said now (`E.asked_elsewhere`, `t_body_tell`).
* **An older one of the same kind, in v0.8.2 too, fixed**: when she came out by our own story in the very look in which a friend's waiting word was due, the
  order was chance: half the time ours was put away as it came out, and both spots were said. What came out is noted first (`t_body_look`: 36 of 72 wrong before).
* `t_minimize.py` watched the enemies near, and there are none where the full check runs it: 1/6 on two nights, and the summary did not show it. It
  watches the player's body as well now (6/6, alone still paused), and `night3.sh`'s summary counts every FAIL line.
* Known, left alone (review): a friend's state "X_PE" is played through its base state "X", which is not asked again whether it takes the player; and a state
  name with a space is not recognised there. No prop in the kept logs has either.
* **The whole check on this code**: `night3.sh` 2026-12-29 (before the two last doll fixes): suites 247/272 and 245/272, the rest skipped, none failed; lifts, mech,
  drawers, host's world, Rose, Mercenaries, three players all passed. After them (`night_fix.sh`): both suites the same, 10 storms and 4 ordinary
  doll rounds passed, `doll_words.py` 1 in 28 logs (rightly said: the test itself had her out there), three players passed. The doll's first fault (two spots for
  good) did not come up again on v0.8.2's script today in 14 rounds, 13 of them judged, so today's rounds alone don't show that fix: yesterday's log and `t_body_tell` do.
* **v0.8.3** (2026-12-29): the fixes above, packaged. Notes in `dev/release_notes_v0.8.3.md`.

## The launcher's badges (2026-12-29)

`coop8_badges.lua`, by kingkiller1195 for the Molded Together launcher, fitted to our mod. It writes `reframework/data/coop8_badges.json` every 10 s: seconds
together / alone for each chapter, and what was finished (story, rose, mercenaries). A game that finishes something tells the friends `bdone <what> <stage>`;
each that finished the same within 15 minutes is a witness (`seen`). It changes nothing in the game.

* **Fixed before taking it in** (`dev/badges_test.py`: 12 of its checks fail on the first version): a friend in another chapter counted as together; any chapter
  before an ending counted as the story's end; our own Mercenaries run was noted; the rank was missing; and at Shadows of Rose's credits no friend's word came.
* **At those credits there is no player**, and `coop8_ghost.lua` hands no event on without one: they wait in the link's text ("@V"), and the script reads
  them there. At the main story's credits the player stays (seen to the last screen), and the word comes the usual way.
* **Real games** (`t_badges.py`, `badges_all.sh`): a stage lost by time (rank C) and one won (rank B), the story's end, Shadows of Rose's end: in both games one
  friend, one witness, the same result. The event comes as the credits begin (`app.EndingSaveFlow` is there from then on).
* Village of Shadows is 3214231311 (`app.GUIDifficultyType`, VeryHard). `getDifficulty` says 0 in a chapter a script started: nobody picked one.
* Not tried: real players, a real playthrough's end, split screen (player 2's file is in player 2's own copy of the game), a difficulty picked for Rose.
* **The rest of the mod with it**: both suites as in v0.8.3 (247/272 and 245/272, the others skipped, none failed), three players passed, each file saying 2 friends;
  installer tests 30/30, 43/43, 29/29 on a trial build. Cost: about 0.4 ms every 2 s between chapters, nothing measurable in play.
* **v0.8.4** (2026-12-29): v0.8.3 and the badges, packaged. Notes in `dev/release_notes_v0.8.4.md`.

## House Beneviento's baby: hiding with friends (2026-12-29, after v0.8.4, not released)
`coop8_hide.lua`; `t_hide_rules` (no game), `dev/bottest/baby_chase.sh` + `t_baby.py`, `t_baby_lift.py` (two games). Found by trying it with two games:
* **It vanished for one player and still hunted the other.** It takes itself away (`Em1380Core.updateEraseTimer`: IsSuspendable, SuspendTimer <= 0) when
  its OWN game's player is beyond `SuspendDistance`; the point it came from is finished then, and can't bring it out again. Now it stays while any
  player is that near, and a copy for as long as the game that runs it has it (SuspendTimer held above 0). Far from everybody it leaves in both.
* **It stood at the cabinet of a player it had lost and left the one in the open alone**: who runs it was the nearest player, hidden or not. A hidden one
  counts as far away now (`ehide 1|0`), unless it saw them get in: then it comes for them, as alone. Both hidden: it stays with the one it hunted, searches
  and gives up. Hidden = `PlayerStatus.isHideShelf` (cabinets, desk) or `isProne` (under the beds, whose own zone is off for much of the chase).
* **Caught**: down, not dead, and a friend can get them up (the bite is no instant Game Over). But the baby stood over the downed player for good: while
  our player is down and a friend stands, its `Em1380Think.playerVisible` answers 0 and it is let go after 1.5 s: it walks off and hunts the one standing.
  Its bite isn't on its own list of grabs (`in_own_grab` false): its body is tied (`Jacked`) instead.
* **It stood still for good after every change of who runs it** (2026-12-30): taking it back ended the walk it was in, but its walk refuses to follow itself
  (`Em1380.Action.FastWalk.isPermitToNext` compares the types) and the game only ever replaces a walk, never ends one. Now an enemy still in the move that was
  ended for it 0.5 s later gets its actions restarted (`app.ActionUpdater.restart()`; `coop8_enemies_move_refused`, `t_move_refused`). It holds for every enemy.
* **Letting go, once more** (seen once in about 50 catches: in its bite beside the downed player for good): asked three times without an effect, the bite is ended the
  hard way (off our list, its scene's half ended, its actions restarted: `coop8_hide_harder`). `baby_loop.py <s> hard` breaks the usual end on purpose: 7 of 7 went on.
  (In tests, corrected 2026-12-30: put it only where it can walk. The corridor goes from the hall (-294.1,-2.2) north to a bend (-297.3,7.0), then west along
  z 9.5 to 11.5 to the bedroom's door (-304.2,11.0); x -300, z -1 to 5.5 is a void behind a wall, where it walks on the spot for good ("stuck at the door" was that).
  The lab's number-lock door, open by then in a real game, has to be taken away or unlocked (`LABDOOR`); a god-mode player is held for good; with every player
  more than 10 m from it (`SuspendDistance`), it leaves by itself as in the plain game.)
* The friend's body lies under the bed by itself (the game's "Crawl_Loop_UnderBed"), and is hidden when it is too close to one's eyes.
* It is a boss to the hand-over (at most every 10 s), but for a downed player.
* **The lift out was two traps for the one who came second** (`coop8_lift.lua`, `t_lift_rules`, `lift_escape.py` from fresh games):
  the friend's "call button off" arrived while our own lift was still being switched on, so our car never came down, and the shaft's door opened onto nothing;
  and the lift's own class (`PropsElevatorController_Ev04`) leaves the closing of its doors to the escape scene while its progress is 2, which nobody
  plays any more once a friend's escape has taken the story past it: the car stood there with its doors open. A lift's own parts (its buttons, shaft doors,
  the light over the door) are each game's own now, and a press after the escape puts that progress back to 0: the doors close by themselves.

## What friends blow up (2026-12-29, after v0.8.4, not released)
`coop8_blast.lua`; `t_blast_rules` (no game), `t_blast.py` (two games). Pipe bombs, mines, flashbangs, grenades and Chris's air strike went off unseen and
unheard for everybody else. Each game keeps spares of every kind (`app.ShellManager`'s stocks): the thrower's game says where its own one is and where it
went off, the others show the model and set a spare's effect and sound off there. No damage from it (that goes by the enemies' health).

## Bots that play (2026-12-29, dev only)
`snip/player_bot.lua` walks (its own way-finding over the real ground), crouches, opens doors, uses, reads, picks an item for a slot, fights and revives, all
through a virtual controller. `play_walk.py` plays a chapter with it, `sweep_use.py` uses everything around and compares both games after each thing,
`play_all.sh` goes chapter after chapter. `p2.sh <command>` runs any of it on the second pair (copies 3 and 4) beside the first.

Found by them (2026-12-30):
* **A gate that is there twice** (`Before_Dynamic` / `After1_Dynamic`: the village keeps two versions of some props, one switched off; same name, same
  place, so one id). The first one found was read. When that was the one switched off, the bar of the double gate at 8,-41,122 stayed across it in the
  friend's game. Now the one that is on is read, and a switch from one to the other is never sent as a change. `t_twin_rules`, `t_obex.py`.
* **The barricade shelf in the first lycan siege** (`sm83_219_Shelf_...`, GimmickSuccess -> `Event` with `InteractEventSet`): one player's push took the other
  player along for two seconds, from anywhere; pulled back by one of them it could never be pushed again by the other. Now the friend's copy goes
  straight to its end once the animation has played, and each move is told with a number, the newest wins (`gshelf <id> <1|0> <n>`; v0.8.4 only knows the push). `t_shelf_rules`, `t_shelf.py`.
* **Chris's tank** (`sm84_168_Tank_00_Break`, c03_1_Main 510-600): each game counted its own strikes, so taking turns needed up to five instead of three. A strike
  is told now (`prog <id> <n>`, the higher count wins; two within the same second still count once), and a count of three breaks it in every game. And the tank is hidden until your own player walks past the
  area that shows it (`Mycorrhiza_SwitchArea_On`): a friend moved past it by the scene had no tank at all. Shown now when they come near. `t_tank_rules`, `t_tank.py`.
  The other walk-in switches (`area_scan.sh`, all chapters: `results/soft/areas_*.txt`) are ones each player walks through on their own.
* **Both in Beneviento's lift at the escape, one presses**: the friend's lift, still waiting for the escape scene, took no notice of the press; the other rode up alone.
  Their press is held until the scenes are over in that game too (2 s without one), then the doors are freed and the button pressed (`coop8_lift_held`).
  And this button has no `InteractEnd` as the other lifts' have: a press is `PlaySwitchSE` (`coop8_lift_pressed`).
  A press of your own between the scene's two halves was lost too, with the button off and the car down for good: held the same way, and at the end the button is
  pressed whenever the car still stands at the bottom (`coop8_lift_goes`). `t_lift_rules`, `lift_pair.py`, `lift_late.sh`.
  And "in the car" was a square of 3.2 m around its middle: a player its scene had left just outside the door of this one, which stands turned by 115 degrees, counted as in it, and it
  left without them. Asked against the car's own walls now (its mesh's box in its own frame), so theirs stays for them.
* **A shelf broken in one game, whole in the other** (the reservoir's, c02_4): a prop's id holds its place, and the broken shelf's had moved by 1.4 m, so it was
  another prop there, whose breaking was no news. A shelf keeps the id it was first seen with (`coop8_gimmicks_shelf_id`). `t_shelf_rules`, `t_shelf.py break`.
* **What a Restart takes back** (review of the above): kept over it, the shelf pushed itself before the door again and a fresh tank had its strikes. What goes both
  ways or is counted is dropped with every world of ours that goes (`coop8_world_gone_listeners`), and with a friend's what they said of it. `t_moves_world`,
  `t_shelf.py restart`. Two friends' air strikes within 4 s left the one missile switched on (`coop8_blast_again`).
* **A second review of all of the above** (2026-12-30), five findings, each with a test that failed first: a shelf pushed within 6 s after a scene that takes the player out
  of play slid back by itself, solo too (what is known of it was dropped with every such scene; now only with a world: `t_shelf_scene`, `t_shelf.py scene`); a friend's "my world went"
  (`eworld`) only got through from the first of several friends, and another guest's would have taken back the host's marks (`t_eworld_rules`); a corner of Beneviento's car lay outside
  the old square; our own lost lift press looked for the lift twice a second for as long as we stayed (every 3 s after two minutes now); a friend in another chapter had their bombs shown here.
* **The factory's lifts, taken together** (2026-12-30): the goods lift's car is 10 x 9 m and its buttons are 4.4 m from its middle, so nobody ever counted as in it and it always
  left with one player; and its own object (so its id) goes up and down with it. The open platform at -248.4,281.3 names no car (`ElvGameObject` nil): the thing that rides is its `InnerDoorGameObject`.
  Both go by their own walls now, and a lift is found by its place on the map whatever its height (`coop8_lift_find`). `t_lift_rules`, `factory_ride.py`, `factory_go.sh`.
* **A shelf pushed within 3 s of its room loading** was taken for one found like that, and the friend never heard (`coop8_gimmicks_shelf_found`, `t_shelf.py restart` in fresh games).

### Rose's House Beneviento: the mannequins and a step that kept the player (2026-12-30, v0.8.5)
* **The ones that stand still under your eyes are `em1401`** (step c10_2_2_Main 440 on; `em1400` of Chapter 10_2_3 has the same class, but no in-sight markers: it only wanders). Our look sharing matched em1400 only and did nothing for them. Now `/em140%d`: with only A looking, B's game (which runs it) has it stand (`ContinuousStop`, its own camera false).
* **Its killing grab drags Rose 2.4 m into the floor.** The game over that follows is refused here, so she sat down there, out of reach of most places a friend can stand. Now she goes down where she last stood on her feet (`coop8_revive_sunk`), the grab ends at once, and the mannequin goes back to where it was 4 m off on its way (`coop8_enemies_back_to`): put up on the spot it had her again within a second, and a friend's game that took it over in between ran it under the floor.
* **A story step that gives the control back was left before it did** (real soft lock): step 350 takes the player's control (`app.PlayerFsmSystemSetParameter`, PlayerMoveStop), 370 gives it back half a second in. With the friend further on, ours was pushed out of 370 at once and that player never moved again. Now such a step is waited for (`coop8_story_lock_wait`), and if it was left all the same the control is given back 5 s later (`coop8_story_lock_free`).
* **A step that works on the player runs to its end** (`app.PlayerFsmActionParameter` in its folder): 230 gives the control back 2 s in and switches the third doll puzzle on after that. The friend further on, ours was moved out in between, and the puzzle stayed off in that game for good (seen in the walk of 2026-12-27 already, not followed up then). `blackout.sh`.
* **The three doll puzzles** (`Ch10_DioramaPuzzle_00..02`, two, three and four dolls): a doll put in was shared as an item slot's use, one taken out wasn't. Its item came into both bags, the doll stood on in the friend's game and could be taken a second time, and for the one who had put it in the place stayed taken. Now `doll <puzzle>/<doll> <the state it left>` (coop8_rose.lua). `dolls.sh 02 00`, `t_doll_rules.lua`.
* **From the review of 2026-12-30** (no game had shown them): in a party of three or four the host hands the enemy over (`E.own_pass`), and there it wasn't drawn out of the floor; a staircase it had come down counted as the floor it was under (`coop8_enemies_back_to`: steeper than any stairs now); a story step the friend's game reached another way (the "jump") left a step that held our player at once (`step_holds_us` for both).
* **The factory's open platform, ridden for real** (2026-12-30): both up, both down on the friend's press, and one alone with the other staying: all right in both games (`factory_plat.sh`, `plat_all.py`). Bots are put into a room that isn't loaded with `room_go.py`: whoever stands in a room is a part of it, and a warp out of it leaves them switched off with it. And a press sent through the bridge has to be made inside the game's update (`_elev_press.lua`): outside it a passenger's place reads old.
* **Four games at once take about 58 GB** in the bigger chapters (14.5 GB each; it stays level, nothing leaks) and all of them then stand still for 1.5 to 4 s again and again: one pair at a time there.
* **Miranda missing in one game** (owner 2026-12-30: "not synced at all"): a spawn point asked for while PauseProxy says "paused" goes to SpawnWait with its body switched off, and a scene that brings the enemy out misses it: she was never switched on in that game. The mod lets the world run on in co-op, but the game's own code still sees the pause (a menu, the bag, a close-up, a note). `coop8_nopause_spawn_asked` drops `SpawnInfo.IsCheckPause` as the enemy is asked for. Tests: `mir_box.py pause`, `mir_try.py`, `t_boss.py miranda` (same place, hits both ways, beaten in both), `t_spawn_pause_rules`.
* **A pause left on for good** (same day): an item's close-up and a note let their pause go only in their own update. Carried off meanwhile (a friend's story step, a scene) their room was switched off, and that player could use nothing and brought no enemy out any more. A close-up whose item is off for 1 s is ended with the game's `InteractManager.EndDetailSearch`; the pause a note or an item asked for is kept with its object (`coop8_nopause_askers`) and let go once the object is off and no screen is up. Tests: `pick_warp.py 0.3 ri2010`, `note_press.py ... off`, `t_closeup_rules`, `t_pause_left_rules`.
* **Review of the pause fixes** (2026-12-30, read from the game's code): a pause type is one flag, not a count, and has no owner. So: a close-up whose item is destroyed counts as off too (`NowDetailSearch` says no then); the game's own `DetailSearch.EndDetailSearch` puts the item back in its place, called without its `OnEndDetailSearch` (that would put it in the bag); a note's release also ends its muffled sound (`InteractHelper.Out_InteractFilePauseSE`); an enemy already waiting when a menu opens is let out as well (`spawnWaitInstance`); a room being loaded (type 1, no screen up) still holds spawns back. Tests: `pick_end.py warp|destroy`, `bag_look.py` (an item examined out of the bag is left alone), `mir_box.py pause`.
* **coop8_blast costs a quarter** (0.096 -> 0.027 ms a frame): the bomb stocks are asked for once a second, not every frame. v0.8.5 against v0.8.4 in a fight, before that: +0.1 ms.
* **An enemy snapping back as it changes hands** (2026-12-30): a copy is drawn on the friend's line, its capsule follows on foot; across a wall or a door still shut here it stays behind (5.6 m in ordinary play, 13.9 m after a test put), and as our game took the enemy over, it jumped back there. The baby then went straight back to the friend's game, where a boss stays 10 s: it walked past a player in the open at 1 m. `coop8_enemies_body_left` / `bring_body` warp the capsule to the body first. Jump at a hand-over now 0-0.3 m. Tests: `baby_out.sh`, `snip/_bodygap.lua`, `t_body_left`. (A god-mode test player the baby has caught stays held, so "A is hidden" fails after it: not a fault.)
* **Every boss with one player's menu open the whole time** (`boss_paused.sh`, `paused_run.sh`, `snip/_pause_hold.lua`): Miranda, Heisenberg, Urias, Angie, the baby, Lady Dimitrescu and a daughter come out in both games; with the fix off, Miranda waits 21.7 s (the test sees it).
* **A crash in the game's drawing code while a save loaded** (A, 2026-12-30 11:51, re8+0x4bd00b6, as on 2026-12-23; no mod code on the stack): a buffer that was never made. The same test six times after it: 6/6, no crash (`world_soak.sh`). Dump: ref/crashes/A_2026-12-30_1151_hostworld.dmp. Cause not known.
* **Urias "run by both games"** (the last check, 2026-12-30/31, 4 looks of a limit of 3): only while his entrance scene (c31e500_01) still ran in one game; the test sends B into the hall 15 s after A, so B's scene ends ~8 s later. Outside a scene 0 looks in both repeats. `t_phases.py` now counts looks during a scene apart (each game plays its own scene on purpose).
