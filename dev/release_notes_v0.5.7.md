# village-coop v0.5.7 (test build)

**Closets, drawers and barricades.** One of you opens a closet, a drawer or a cabinet, shuts it, or kicks in a
barricade, and it's now done in the other's game too, prompt and all. Before, the other game only played the
animation: its closet looked open but still had to be opened again (from the playtest).

**A missing lycan.** After one of you loaded a save or restarted from a checkpoint, a lycan could be missing from the
other's game. Fixed (found by the test games).

**Big fights over Steam.** In a fight with many lycans, the enemies' part of an update could be more than the 1,200
bytes Steam sends as a quick packet, so Steam sent it the guaranteed way: when one packet was lost on the internet,
every update after it waited until it was sent again, and the lycans froze, then jumped. Now a big update goes as
several quick packets that your friend's game puts back together. A lost one costs one update (a twelfth of a second),
smoothed over like any other. In the test games, with a bad line (0.15 s each way, 5 percent of packets lost) and
updates the size of a big fight, the enemies' updates stopped for over a third of a second 31 times a minute before;
now not once in two minutes of it.

**Your friend walking and running.** Your friend's body stepped unevenly: from one frame to the next it went at
about half their speed, then at 1.4 times it. It was placed at a moment of each frame that wandered by up to 20 ms, by
a clock that only counts whole milliseconds. Now it is placed by the game's own frame time, as everything else is: in
the test games, jogging back and forth, 8 frames in 10 move at their speed give or take 6 percent (before: anywhere
from half to 1.4 times). And when your friend turned round at a run, their legs went to walking and back within a
tenth of a second at every turn; now they keep running through it.

**Rose's hair.** Rose's hair drew as a thin, see-through net: her hair material cut most of each strand away. It now
draws as full strands, front and back (seen in the test games; there's no Rose of the game's own there to compare).

**Rose with the knife.** When your friend played as Rose and held the knife, you didn't see them at all: Rose has no
knife animations of her own, so her body never finished loading and was rebuilt every 20 seconds (v0.5.6 had this
too). She now uses Ethan's knife animations. Found by the test games.

**Your friend's guns.** The gun in your friend's hand and the one on their back were drawn where the body had been a
frame earlier: about 4 cm behind while jogging, up to 14. They now move with the body: 0 cm off in the test games.
Something your friend carries got the same change, but we had no way to test that one.

**A possible freeze in fights.** On some frames your game could reuse the list of enemies it made on the frame
before, after the game had already removed some of them. Touching a removed enemy is what froze games in earlier
versions. Your game now makes a fresh list every frame. Found while checking this version's changes.

**Smaller fixes to your friend's body.** When it's rebuilt (after a load, or when your friend switches characters),
it no longer keeps running for a moment while they walk. And it's no longer moved while your game is loading,
because a load is when the body gets removed.

**Joining.** When your friend joined or came back, your game stood still for about a second while it sent them where
everything is. Now it sends it without stopping.

**Still open from the playtest:**
- The friend's inventory that wouldn't open after rejoining: tell us whether the map (M) and the pause menu still
  open, and whether restarting the game fixes it. If Tab opens nothing, your game now writes what it's waiting for
  to the log: please send it.
- The friend's place in the cellar: we couldn't make it happen in the test games. What did it look like - inside
  you, floating, in a wall?

**Notes:** a test build. You can still play with a friend on v0.5.6: your game sends updates in parts only to a
friend whose game says it can put them together, and an older game gets them whole, as before. The fixes above need
both of you on v0.5.7. Send `re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they
show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
