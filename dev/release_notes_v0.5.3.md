# village-coop v0.5.3 (test build)

Fixes from the 2026-11-30 playtest.

**Weapons are each your own.** When one of you picked up a weapon (the knife, the first handgun, the shotgun), the
mod took the same weapon out of the other's world and put a copy in their bag. That copy wasn't the game's own
pick-up. The friend's game froze picking up the knife while its copy was being taken away, and crashed twice in the
first lycan attack, the first time while firing a shotgun the mod had put in their bag. Now weapons, maps and upgrade
parts stay in each world for each of you to pick up yourselves, like Lei and treasures. Key items (keys, crests, the
chain cutter) still go to both of you. Nothing the friend picks up is handled while a scene or event runs in your game.

**Coming back mid-fight.** After a load (you press F on the loading screen), everything that happened while you were
away used to land in the first second: story steps, props, enemies. The friend's game crashed less than a second after
such a burst in the barn fight. Your story now waits until your game has settled (6 s), and props follow a couple at a
time (both the ones from before your area loaded and the ones arriving meanwhile).

**The cellar lycan.** Your friend's story steps could move your story backward: your game had moved on by itself when
the friend's older step arrived, and it was put back on that step. The step's setup ran again, and the cellar scene's
lycan came out early, outside its scene, so the scene had none. Your story now only ever moves forward; when a step
of your friend's is one you're already past, your game tells theirs where you are, so theirs catches up.

**Getting back up after a lycan's grab.** When a lycan's kill grab put you down and your friend got you up, you
stayed stuck: the grab was still holding your player, because the game was waiting for the game over the mod had
refused. Your friend now frees you from the grab when they get you up (tested in the barn fight: grabbed down, got up,
walking again).

**Joining a session that's already playing.** Picking a session in the Co-op page (Search sessions, Quick join,
Invites) whose host is playing now starts your game from your latest save at once, without pressing Continue. With no
save, you're asked whether to start a new game.

**Books and other things you look at.** Only cutscenes (scenes you can skip) pull your friend in now, judged on that
very scene once it has started. A scene you play in or look at something in (a book, Rose's crib, carrying her) stays
yours.

**Your character in first-person moments.** When the game shows a moment from Ethan's eyes in a third-person game
(putting Rose in her crib, scripted events), your character's face, eyes and hair are hidden while the camera is at the
head, so you no longer see Heisenberg's face from the inside.

**Chris (tactical gear) has his eyes**, and **a first-person player carrying the baby** holds her in both arms in the
friend's game (the same poses a third-person player shows).

**Still open from the playtest:** lycan grabs don't show in the other game (next on the list); a closet one of you
opens still has to be opened again by the other; the friend's inventory that wouldn't open after rejoining (putting
the knife back after a load was tested and the inventory opened: tell us what happens when you press Tab); movement
looking jittery; first person walking faster than third; Rose's hair; the delay before Mia's cooking scene (your game
waits for its own story to catch up first, on purpose); the friend's place in the cellar.

**Notes:** a test build. The fixes above were tested in two test games: the first lycan fight played through with one
game carried along, and twice restarted in the middle of it and caught up, without a crash; the friend's two crashes
couldn't be made to happen again there, so tell us if a crash comes back. Both players should have v0.5.3. Send
`re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show your Steam name and
SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
