# village-coop v0.5.8 (test build)

**Your friend's poses.** When your friend opens a closet, crawls under the wire, climbs a ladder or is grabbed by a
lycan, their game sends you their pose, and your game puts it on their body. It was put on by a clock read at a
moment of each frame that wandered, in whole milliseconds, so from one frame to the next the pose moved between 0.85
and 1.15 times as far as it should. Now it moves by the game's own frame time, as your friend's body already did when
walking and running (v0.5.7): in the test games, every frame within 1 percent.

**Enemies your friend's game runs.** The copies of the enemies your friend's game controls had the same problem: from
one frame to the next they moved between 0.86 and 1.19 times as far as they should, and up to 21 ms out of step with
your friend's body. They now use the same frame time as the body. There was no fight in the test games, so this was
checked by the moment the enemies are drawn at, not by watching a fight.

**Your friend's arms.** When your friend raises or lowers a gun, their arms fade in or out over a fraction of a
second. The fade moved in uneven steps, between 0.7 and 1.5 times a frame's share. Now it's even: in the test games,
8 steps in 10 within 2 percent.

**After a stutter.** When your game stutters (a frame of a tenth of a second or more), it doesn't skip the lost time:
it catches up over the next frames, running faster until it has. Your friend's body, their poses and arms, and the
enemies your friend's game runs didn't catch up with it: they jumped ahead by the whole stutter at once (37 cm at a jog
for a 76 ms stutter), then moved at about half speed while the rest of the world caught up. Now they catch up with
the world. Only a freeze of about 0.8 s or more, which your game skips instead of catching up, still makes them jump:
your friend went on moving while your game was frozen. In the test games, with the game stuttering about once a
second, your friend's jogging body jumped 31-44 cm ten times before, and now not once; their poses, arms and the
enemies' moments now move within 4 percent of the world's pace through every stutter (before, from a fifth of it to
seven times it).
When your game runs below 30 frames a second for a while, it can't catch up any more and skips time every few
seconds; then your friend keeps their real pace, smoothly. In the test games at about 18 frames a second, your
friend's jogging body moved between 0.92 and 1.09 times as far as it should from one frame to the next, and never
jumped (v0.5.7: between 0.49 and 1.60 times, and 2 jumps of about 35 cm).
Also, the clock they move by could step back by up to 16 ms after a stutter: they twitched backward for a frame. The
times your game sends your friend with your position went backward too. In the test games, 10 times in 6 stutters
before; now never.

**Still open from the playtest:**
- The friend's inventory that wouldn't open after rejoining: tell us whether the map (M) and the pause menu still
  open, and whether restarting the game fixes it. If Tab opens nothing, your game writes what it's waiting for to the
  log: please send it.
- The friend's place in the cellar: we couldn't make it happen in the test games. What did it look like - inside
  you, floating, in a wall?

**Notes:** a test build. You can play with a friend still on v0.5.7: nothing your games send each other changed. Each
fix is in how your own game draws your friend, so each of you sees it once your own game has v0.5.8, except the
stutter fix's second half, which helps what your friend sees of you. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
