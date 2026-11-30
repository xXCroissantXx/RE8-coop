# village-coop v0.5.1 (test build)

**Tested in Castle Dimitrescu.** The owner's castle save (Chapter 2-2, after the handcuffs, at the safe room and the
Duke) was played in both test games, one in first person and one in third.

**Fixed: the Duke stays your own.** The mod shares how enemies, animals and villagers move: the game of the player
nearer to one runs it, and the other game follows. The Duke was counted among them, so one game switched its own
Duke's mind off and moved him from the other game's, though his shop is each player's own. He is now left to each
game (he still appears in both).

**Also checked in the castle (no change needed):** a castle door opened in one game opened in the other 0.8 s later;
your friend's dot on the castle map sat in the right room, 9 m from you; all six characters built with their guns,
coat physics and faces; items dropped for each other (an herb out on the castle's ground); your kit, Give an item and
the marker as in the village.

**Notes:** a test build. Both players should have v0.5.1 (with a v0.5.0 friend, the friend's game still takes your
Duke over). Not reached in the save: the daughters, Lady Dimitrescu's chase, the moroaicas. Send
`re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show your Steam name and
SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
