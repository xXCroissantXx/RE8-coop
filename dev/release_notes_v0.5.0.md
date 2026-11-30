# village-coop v0.5.0 (test build)

**New: give your friend an item.** Village has no item box you open, so the co-op page now has **Give an item**
(pause menu > Co-op, or F9): your ammo, healing items and crafting materials, one, half or all of a stack, straight
into your friend's bag wherever they are. If their bag is full it comes back to you, with a note on both screens.
Weapons, key items, treasures and Lei stay your own (key items are shared anyway).

**New: the friend marker.** A small chevron over your friend's head with how far away they are, once they're 10 m
off or more, in the game's own quiet style: off-white, amber when they're hurt, red when they're in danger or down
(then it shows near too, with "DOWN"). Look their way and their name shows over it with a thin line of their health.
It stays over them: nothing sits at the edges of your screen, and it hides on the game's own screens (menus, the
typewriter, the shop, the map), in cutscenes and loading screens. The name is your session's other player (or the
Steam friend you joined), otherwise the character they picked. Settings > **Friend marker**: When far (the default),
Always, or Off.

**New: your friend on the map.** Open the map and your friend is a small dot with their name, pointing the way they
face, where they are (an arrow at the map's edge when they're off it).

**Fixed: the story's item boxes.** Where the story takes your things away for a while and gives them back later, the
game keeps them in a hidden item box. Each game does that by itself, but the mod read it as a change:
- your friend's game lost every key item you both had (they were "used up" in your bag), and
- your weapons record dropped your weapons, so a load you chose that landed in that part could have put them back
  into the emptied bag (and the story would then have given them twice).

Now the key items and your weapons record wait while the story holds your things, and nothing is sent.

**Fixed: a Restart keeps the game's values.** The pause menu's Restart and the game over screen's Restart are the
game's own retry: your Lei and upgrades go back to the checkpoint, as in the game. Before, if that load went through
the same call as Continue / Load Game, the mod put your record back on top (the Lei picked up since would have come
back twice).

**The pause menu's Co-op page** now reads: Go to my friend, Give an item, Session, Settings, Join a friend (Leave co-op
in its place while you're linked), Back. Settings: Friend's body, Friend marker, Co-op messages, Supplies, Your
character.

**Also fixed (from a review of this build):** the marker no longer freezes where your friend was when you hide their
body; the Steam friend you joined shows by name; a Restart's mark ends with its own scene change, so a load you choose
right after is still put back; a key item counts as put away by the story only while the story's box has just filled
up; your friend using up a key item while yours is put away takes yours out when it comes back; give messages always
show (they answer your own action), and the health share no longer writes a log line each time.

**Notes:** a test build. Both players should have v0.5.0: a v0.4.5 friend still gets what you give (as if you'd
dropped it far away: it goes to their bag), but shows no marker for you and sends no health. Tested on two copies of
the game on one PC, one in first person and one in third: the story's own item box swap run in one game (its key items
stayed in the other, its weapons record kept its weapons, and a load meanwhile waited); 5 bullets given and arriving;
a full bag sending herbs back; health at half and full showing on the other game within half a second; the marker's
place ahead, beside, behind and off the screen (none), in both games, with screenshots; your friend's dot on the map
landing on the house they stood in, 20 m away; the marker hiding over the typewriter's save screen; the menus' pages
(paging 9 items in 6 rows, the amounts, the notes); the in-game suite (56 pass, 0 fail in the first-person game; the
skipped ones need a fight or a cage), the two-game tests (characters, discards, loads with no engine errors, aiming,
head look, your kit across a load, gives, health, the story's box) and the installers (80 checks). Not tried yet: the
pause menu's Co-op page with real keys since the new layout (its lines are checked), a real death's retry (a bot can't
be killed by a script), the story's own strip in a real chapter, the map in other areas (the castle, the factory), and
two real players. Send `re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show
your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
