# village-coop v0.5.11 (test build)

Fixes on top of v0.5.10. **Please update, both of you:** one of them is a crash, and one is enemies you couldn't hurt. Tested with two copies of the game
on one PC; **it hasn't been played by two people over Steam yet**.

**A crash when the mod puts something in your bag or takes it out.** This covers your friend's key items, gifts,
discarded ammo, and your weapons and Lei coming back after a load. The mod did it at a moment the game doesn't allow. A
single item rarely crashed the game, so it looked random, sometimes right after a load or at the start of a chapter. It
is now done in the inventory's own update: 3,600 changes in a row without a crash, where the old way crashed the test
game within about a hundred. Earlier versions did it the same way.

**Lycans that took no damage.** The game uses a dead lycan's body again for a later one. If your friend's game had been
moving the first one, the next one in that body ignored your hits; only your friend could hurt it. Earlier versions did this too.

**Bosses that died in one game only.** Heisenberg and the armoured Urias could stay alive in the other player's game. Their
death is now shared. Bosses were tested by a script, not by playing the fights.

**The host's world in Chapter 1.** The guest was told the host's world "couldn't be read", and started from their own
save. Chapter 1's world is a small one, and the mod took it for a broken one.

**The host's world in other chapters.** v0.5.10 was only tested in Chapter 2's village and castle. A guest loading the
host's world has now also been tested at the start of Chapters 1, 2_3 to 2_7, 3_1 (Chris) and 3_2 (the game's own chapter
numbers), several of them in third person too. These were each chapter's first minutes, not a whole chapter played.
- In Chapter 1 and as Chris, the guest gets a copy of the host's bag: the game gives those characters a bag of their
  own. Everywhere else they keep their own weapons, items and Lei. Their own save stays as they left it.

**New since v0.5.9?** The host's world, the world check and several smaller fixes came with v0.5.10: see its notes.

**Back up your saves first**, as with every test build. The mod also copies them at every game start, into
`reframework\data\save_backups`, and keeps the last 20. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
