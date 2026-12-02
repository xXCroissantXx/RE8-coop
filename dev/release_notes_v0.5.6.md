# village-coop v0.5.6 (test build)

**Smooth interactions** (owner: "only certain animations were choppy or jittery like when he goes under the barbwire
and when he opens the closet doors things like that"). When your friend crawls under barbed wire, opens a closet,
pushes a shelf, or does anything else where the game takes over their body for a moment, your game shows it from the
pose your friend's game sends several times a second. Six things made it jump:

- **Over Steam, the pose went the slow way.** Written out as text it was about 1,700 bytes, more than the 1,200 bytes
  Steam sends as a quick packet, so it was sent the guaranteed way: when one packet was lost on the internet, every
  update after it waited until it was sent again, then all came at once. Your friend's body froze, then jumped. Two
  games on one PC hardly ever lose a packet, which is why our tests never showed it. Now the pose is packed four times
  smaller (an update during these moves is about 435 bytes) and goes as a quick packet: a lost one is one pose missing,
  smoothed over.
- **The move's own animation never played on your friend's body** - not since v0.2. Under the pose your friend's game
  sends, your game was meant to play the move itself (the crawl, the closet), but the animation was handed to the game
  the wrong way and never loaded, so the body stood still under the pose. Now your friend's game sends where that
  animation is, your game loads it, and the body plays the move; the pose your friend's game sends keeps it exact.
- **When poses stop for a moment** (a hiccup on the line), the body now carries on the way it was moving and slows
  down, then catches up smoothly when the poses come again. Before, it froze, then jumped to where your friend was.
  A first-person friend's body can still drift off their real pose during a longer hiccup (over a tenth of a second),
  and comes back smoothly: their game bends their body for its first-person camera, and the move's own animation,
  which fills the gap, isn't bent that way.
- **The pose switched on and off.** At the start your friend's body went to the move's first pose in one frame, and at
  the end straight back to its own animations, before it had settled. Now the pose eases in and out over a fifth of a
  second, and keeps coming for a little longer after the move, while the body settles.
- **The arms jumped on and off in one frame**: at the start and end of these moves, when your friend took out or put
  away a gun, and, with no gun in hand, for the hand that reaches out when they open a door, a drawer or a closet, or
  pick something up (out and back, up to 89 degrees each way). Now the arms fade in (0.15 s, so a quick hit, block or
  shot still shows) and out (0.3 s), and the lean of an aim follows them.
- **Every change from one of your friend's animations to the next was meant to blend over a few frames, but didn't
  blend at all**: the blend length went to the game as a whole number, which it doesn't read correctly. Now these
  changes blend. And a first-person friend's body switched between two sets of animations whenever its legs and arms
  changed (around these moves, and at landings, vaults and hits), and each switch restarted both, so the arms and legs
  snapped. Now it stays on one set (except for a few moves a weapon's set has another animation for, like the punch).
  And dropping down and landing now blend in the way your friend's own game blends them (a drop over a third of a
  second, holding the pose before it while it comes in), where they took a fixed four frames: the legs flicked into a
  drop, up to 22 degrees in a frame, and some landings jumped 12.

In a test (pushing a shelf, watched from the other test game), the friend's arms and legs jumped up to 88 degrees in a
single frame before; now at most 15 degrees beyond what the friend's own body did in that frame for a first-person
friend, and 10 for a third-person one. With the updates held back 0.3 s of every second (a bad line), a third-person
friend's body had no jump over 6 degrees, where before the gap ended in a 16-degree jump. Falls and landings of a
first-person friend: 5 snaps of up to 88 degrees before; now at most 7 degrees beyond their own body's.

**Lycan grabs.** The grabbing lycan's pose is packed the same way (about 270 bytes instead of 740), so a grab's update
fits a quick packet too, unless many other lycans are about.

**Walking, stopping and turning.** The same unblended changes made your friend's legs jump at every start, stop and
change of direction: half of those jumps were over 42 degrees in one frame. Now half are under 4 degrees, and none
went over 15 in the last two test runs (landings included; there was no vault in them). This may be a good part of
the jitter you saw while your friend walked or ran.

**Still open from the playtest:**
- A closet one of you opens still has to be opened again by the other.
- The friend's inventory that wouldn't open after rejoining: tell us whether the map (M) and the pause menu still
  open, and whether restarting the game fixes it.
- Rose's hair, the friend's place in the cellar.
- Found by the test games: after one of you loads a save, a lycan can be missing from the other's game.
- In a big fight (many lycans at once), the enemies' part of an update can still be too big for a quick packet, so
  their movement may hitch when a packet is lost. Next on the list.
- Your friend's walking speed still evens out a little less than it should between updates, as in v0.5.5.

**Notes:** a test build. **Both players need v0.5.6**: an older game can't read the packed pose, and would show your
friend walking through these moves. Send `re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any
report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
