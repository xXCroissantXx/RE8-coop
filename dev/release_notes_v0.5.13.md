# village-coop v0.5.13 (test build)

**A friend who has never saved can now join you.** Until now the guest needed a save of their own to start from. Tested with two
copies of the game on one PC, with the saves hidden from one of them. **It hasn't been played by two people over Steam yet, nor on
an account that really has no saves.**

**How it works for a guest with no save**
- Join a host who is playing, from the main menu: **Co-op** > **Quick join**, **Search sessions** or **Invites**. You
  start beside the host, in first or third person as you chose, with a copy of the host's bag.
- Your play statistics and challenges start empty: the host's aren't copied.
- **If you die or choose Restart**, you come back in the host's world with your own things.
- **Nothing is saved until you save at a typewriter** and pick an empty slot. From then on that slot is your co-op save with this host,
  and checkpoints save there too, as in v0.5.12.
- If the host's world can't be sent (a long cutscene, an older version), you're told why and stay at the main menu. Leave the session
  and join again.

**Guests who have saves:** nothing changes. The mod takes a player for one without saves only when the game, its main menu and the
save folder all say so.

**Just installed the game?** If you see "you have no save to continue", close the game once, start it again and join again.

**Also fixed:** about 1 time in 1000 the mod read a list of the game's (doors, enemies, items, story steps) as empty for a moment. It
now reads those lists whole.

**Who needs it:** update both. The guest with no save must have v0.5.13.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. The mod also copies them at every game start, into
`reframework\data\save_backups`, and keeps the last 20. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
