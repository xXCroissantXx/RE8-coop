# village-coop v0.5.10 (test build)

The guest can now play in the host's own world, the two games check each other for differences, and several small
co-op gaps are closed. All of it was tested with two copies of the game on one PC. **It hasn't been played by two
people over Steam yet**, so please read the note on saves.

**Back up your saves first.** The guest's game isn't saved while it's in the host's world, and the guest's own save
should be exactly as they left it. That is new and worth a copy of your saves before the first session. (The mod also
copies them at every game start, into `reframework\data\save_backups`, and keeps the last 20.)

**The host's world.** A guest who joins from the main menu gets a copy of the host's world as it is at that moment
(chapter, story, doors, items and puzzles) and starts where the host stands. They keep their own weapons, items, Lei
and files.
- Already playing, or in another chapter? **Load the host's world** (F9, or the pause menu's Session page) does the
  same. It asks first.
- **Nothing is saved for the guest there:** no autosaves, and the typewriter is off. What they earn there stays there.
  Loading one of their own saves takes them home.
- Dying for real or Restart brings them back in the host's world. If the host leaves, they can play on, and are told
  that nothing is saved.
- If the host's world can't be sent (a long cutscene, an older version of the mod), the guest is told why and starts
  from their own save.
- To always start from your own save, as before: **F9 > Settings > Joining**.
- For now: two players and the main story only (not the third and fourth player, the DLC or The Mercenaries), and the
  guest needs a save of their own to start from. Tested in Chapter 2 (the village and the castle), not elsewhere.

**World check.** While you're linked, the games compare their doors, crates, items and puzzles, and put right what one
of them missed. It waits while someone is near the object or a scene is playing. **F9 > World check** sets it to report
only, or off.

**Smaller fixes**
- A lycan whose grab had taken you down stayed frozen for good once your friend got you up, and no enemy could grab
  you again.
- Shooting or hitting an enemy that holds your friend now ends the grab (lycans, the castle's and the factory's
  enemies; a boss's grab still plays out). Tested on lycans.
- While one of you is down, the enemies go for the one still standing.
- An enemy the game protects from dying could stay at 1 health in your game after your friend had killed it. Tested on
  lycans, not in a boss fight.
- "Go to my friend" no longer drops you into the same fall when your friend is falling or has just died.

**Notes:** a test build. Update both of you: the host's world and the world check need v0.5.10 in both games. Send
`re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show your Steam name and
SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
