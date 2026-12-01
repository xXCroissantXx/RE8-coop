# village-coop v0.5.5 (test build)

**Enemies the same on both screens** (watching the test games: "the lycans seem to have a little bit of
rubberbanding and then also sometimes their jaw gets stretched back"). Each enemy is run by the game of whoever is
nearer, and the other game shows a copy of it. Those copies now look like the real ones:
- **No rubberbanding.** A copy rushed to each update from your friend's game (15 a second) and slowed down until the
  next. Its own animation also pushed it on, and it was pulled back each time. And the game bumped it off where it
  should be, sometimes 2-3 m for a frame or two: against a wall only your friend's lycan had broken, or at the edge of
  a roof it was leaping off. Now each copy is shown where the real one was a moment ago (0.15 s, the same delay as your
  friend's body), moving smoothly between updates, and only that moves it.
- **No stretched jaws.** A lycan's roar is laid on top of its other movements; the copy played it in place of them,
  which pulled its jaw back. Now it's played the same way, and the jaw itself is sent along too.
- **Deaths look the same.** A lycan killed in one game could stay standing, frozen, in the other. Now it falls the
  same way on both screens, whoever killed it. And when you both shot the same lycan, a kill landing right after your
  friend's hit could be missed by the other game: the lycan kept running and attacking there, or got back up. Not
  any more.
In a test fight, before: copies stepped backwards in 11% of the frames they moved, jumped 0.5-3.6 m in a single frame
up to 31 times in 30 seconds, and their jaws were 21 degrees off. Now: none, none, and 0 degrees.

**Who a lycan goes for.** A lycan goes for the nearer of you, and now switches sooner when the other gets clearly closer
(3 m nearer for a second, was 6 m). And a lycan you shoot turns on you for a few seconds (each hit keeps it on you), so
you can pull one off your friend; your friend's shot pulls it back. Some lycans in the barn fight have their own job to
do (calling the others, breaking a wall, waiting on a roof) and may finish it before they come for you, as in the game.
A lycan holding one of you in a grab stays put until the grab is over. And when you both shoot the same lycan, every hit
now counts in both games (a shot landing right after your friend's could be lost).

**Lycan grabs on both screens** (2026-11-30 playtest: "the lychan grab animations are not syncs between games").
When a lycan grabbed one of you, your body already showed the grab in your friend's game, but the lycan didn't: in
your friend's game it was usually somewhere else, often still on the roof it had jumped from, doing something else.
Two causes, both fixed, and checked with two test games in the barn fight (grabbed by four kinds of grab):
- A lycan that leaps off a roof or goes round a wall in one game couldn't follow in the other: the game's own
  collision stopped it at the roof's edge, and it stayed there. Now it jumps straight to where it really is.
- A grab's animation is only loaded in the game where the grab happens, so the other game played a different one.
  Now the grabbing lycan's pose is sent along, the way your own body's is, and the other game shows it.

**Smooth grabs and ladders** ("the animations for the other person being grabbed appear jittery"): the grabbed
player's pose (and on a ladder, the climber's) came 15 times a second and was put on as it came, so it moved in steps.
Now it's blended between those updates, for the lycan too, so both move smoothly and stay together.

**Lycans no longer sink into the ground** ("after the other bot got grabbed and pushed the Lycan the lycan would
slide some times tposing in the ground"). When a lycan roars, the roar plays on top of its other movements, on the
upper body only. In the other game it was played on the whole body, and when the roar was over it stayed on its last
frame for good. The roar ends crouched, so the lycan's hips went down to the ground and it slid around half sunk,
frozen in that pose (after a grab, the lycan you push off roars). Now the other game plays each roar the same way as
yours, and lets it go when yours ends. In a test fight, 45% of the readings had a lycan's hips 30 cm or more off the
real one's; now none.

In the tests, at the moment your friend's game draws them, the grabbed body was within 3 degrees of the real one and
the lycan within 2-3 degrees and half a metre. Other enemies' grabs (in the castle and the factory) go the same way but
haven't been tested yet.

**Still open from the playtest:**
- Your friend looking jittery while walking or running: not looked at yet (the lycans' movement is fixed, above).
- A closet one of you opens still has to be opened again by the other.
- The friend's inventory that wouldn't open after rejoining: tell us whether the map (M) and the pause menu still
  open, and whether restarting the game fixes it.
- Rose's hair, the friend's place in the cellar.
- Found by the test games: after one of you loads a save, a lycan can be missing from the other's game (each game
  remembers which spawn points the other finished, and doesn't forget at a load).

**Notes:** a test build. Both players should have v0.5.5. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
