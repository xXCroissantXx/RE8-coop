# village-coop v0.5.9 (test build)

Fixes from the 2026-12-05 playtest (one player in third person as Chris, the other in first person) and from the video
of it.

**Your friend's character, knife and joins went missing.** For one whole session nothing one game sent on Steam's
reliable channel reached the other: the character your friend picked, the knife in their hand, the doors they opened,
their joins ("Couldn't join"). Their moves still came through. The mod now sends these messages its own way: numbered,
acknowledged, sent again until they arrive, and put back in order. In the test games, with every reliable packet lost
and the quick ones lossy and late, every message arrived, in order, once.

**Doors.** The lost messages took your friend's doors with them (that's fixed above). Also, a door your friend opened
could shut on them. In your game it closes by itself a few seconds later once nobody stands right at it; with you a
few metres away, your game took that close for yours and sent it, and it shut in your friend's game (a door they had
just opened with a key). A door your friend opens is now theirs in your game until you push it yourself or it has
closed again.

**The inventory that wouldn't open after taking the knife.** Breaking your knife tutorial's crate broke your friend's
too, so their tutorial waited for a knife hit on a crate that was gone and kept their inventory shut, again after every
load. That crate is now each game's own, and if the tutorial still holds the inventory shut after 20 seconds of play,
it's let go.

**Stuck examining the truck key.** When your friend took the key while you were examining it, it was taken from under
your examine screen, which then never closed (and you got the key's unopened bundle too). Now their pick-up waits
until you've closed the examine screen.

**Your friend inside you.** When you both go through the same crawl or scripted move (the cellar, under the cabinet),
your friend's body could be drawn above you or inside you. Now it's hidden while it's right on you (within half a
metre), and while you're both in the same scripted move.

**Co-op buttons that restarted the game.** F9's menu let your keys through to the game: opened over the pause menu,
Enter on "Go to my friend" also picked the pause menu's Restart. F9's own menu now opens only in play; over the pause
menu or the main menu, F9 opens that menu's own Co-op page.

**The farmhouse.** Your friend's game took two story steps in one frame. Yours took them in the wrong order, which cut
short the step where the villagers come out: cutscenes started late and Elena never came out. They're now taken in
order.

**Catch up to the host.** The guest now checks with the host every 90 seconds while nothing is going on, and takes any
story step it missed (forward only). **Catch up to the host** (F9, or the pause menu's Session page) does it at once.
In the test games, a guest that dropped a host step on purpose was back on it by itself 9 and 72 seconds later.

**Coats.** Chris's coat flared further and further while the game was paused: fixed. Heisenberg's coat hung stiff,
because its cloth moved bones the body didn't draw: it now swings, on both sides.

**Chris's knife.** Chris stood in his fighting guard whenever his knife was out. His plain knife poses now use Ethan's
third-person ones; his aiming, slashes and guard stay his own.

**Lycans.** The joints a lycan's copy looked up in its first moments went stale and were asked for again on every
frame: both games logged game errors by the thousand (26,550 in a few minutes), the likely reason the lycans weren't
fully in step. They're now looked up once the lycan is out, and again when they fail.

**The crash in the barn.** Your friend's game crashed twice at the same spot (2026-11-30 and 2026-12-05), each time
just after the barn's rallying lycan came out in their game on your game's word. That lycan's entrance is now left to
each game's own story, and an enemy that has just come out plays its entrance for a second before it follows the
other game. We couldn't make the crash happen in the test games: the cause comes from the two logs.

**Also:** after your friend loaded a save, your game logged "friend restarted" 26 times in one second: fixed. A game
running slower than real time (below 30 frames a second, or with long freezes) now says so in its log.

**Still open:**
- "The first person player is faster": in the test games both move at the same speed (sprint 4.18 and 4.15 m/s, walk
  2.64 and 2.65). A game that runs slow is slower in everything, its player too, and its log now says when that
  happens. If you see it again, please send both logs.
- The fence vault your friend's body didn't show: which fence was it, and on whose screen?

**Notes:** a test build. Update both of you: the message fix and the catch-up need v0.5.9 in both games. With a friend
still on v0.5.8 your games still play together (tested), but messages can still go missing as before. Send
`re2_framework_log.txt` and `reframework\data\coopnet_status.txt` with any report (they show your Steam name and
SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
