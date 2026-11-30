# village-coop v0.4.4 (test build)

**New: pick your character.** The co-op menu has a **Your character** line (F9, or the pause menu's Co-op >
Settings): pick who your friend sees you as. 36 to choose from, in five groups:

- **Heroes:** Ethan, Chris (four outfits: casual, night vision, coat, gear), Rose, Mia
- **Villains:** Lady Dimitrescu, Bela, Cassandra, Daniela, Donna, Moreau, Heisenberg, Mother Miranda
- **Villagers:** Elena, Luiza, Leonardo, Grigori, Anton, Sebastian, Roxana
- **Soldiers:** Hound Wolf 1-5, a masked soldier, a soldier in a helmet, Canino, the Agent
- **Monsters:** a Lycan (and hooded, cloaked and masked ones), a Soldat

They move with Ethan's animations: walking, crouching, aiming, the knife, ladders. Your own view stays the same, and
your pick is kept for next time. Lady Dimitrescu comes at Ethan's height.

**New: discard to give.** Ammo you discard in your inventory (the only thing Village lets you discard: pick it,
Discard, Yes) goes to your friend: onto their ground where you stood when their game can put it there (only ammo that
enemies in that area drop), otherwise straight into their bag. If their bag is full, or their game can't take it, it
comes back to you. A message tells each of you where it went.

**Fixed:**

- Picking up something an enemy dropped no longer reaches your friend's game, where the same drop slot can hold a
  different item, which could then vanish.
- Fewer error lines in `re2_framework_log.txt` while a save loads: the friend's gun isn't read while the game builds
  the player.

**Notes:** a test build. Both players should have v0.4.4 for the new parts: a v0.4.3 friend sees you as Ethan and
doesn't get your discards (they come back to you after about 90 s). v0.4.3 and v0.4.4 still find each other's
sessions. Tested on two copies of the game on one PC: every character put on the friend's body and looked at; a pick
worn in the other game within a second, and again after a load; ammo discarded with the real inventory (real keys)
arriving in the other game's bag; a ground drop, a full bag and an unanswered drop; the in-game suite (51 pass, 0 fail;
the skipped ones need a fight, the main menu or the other copy); the installers (80 checks on stand-in game folders).
Not tried: a ground drop of ammo where enemies drop ammo (at the village start they don't, so ammo goes to the bag),
and the four pause-menu tests that press real keys. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).
