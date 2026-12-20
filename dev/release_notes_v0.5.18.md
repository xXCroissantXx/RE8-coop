# village-coop v0.5.18 (test build)

**Fixes for what you found in the 2026-12-19 playtest, plus new features: starting a New Game together, no pause in
co-op, matching enemy drops and an enemy health bar.** Each fix has a test that failed before it and passes now.
Tested with two copies of the game on one PC.
**It hasn't been played by two people over Steam yet.**

**New**
- **New Game together:** when the host starts a New Game, every guest starts it too, at once, on the host's difficulty
  and in the host's view (first or third person). No question and no difficulty screen. A guest who is playing is taken
  back to the main menu first. The guest's checkpoints go to a new co-op save, never to their own autosave.
- **No pause in co-op:** while you're playing together, the pause menu, the inventory and the map no longer stop the
  game, and neither do cutscenes. Enemies keep moving while a menu is open, so find a safe spot first. Playing alone,
  the game pauses as before.
- **Enemy drops match:** when an enemy drops lei, scrap or anything else, both games drop the same item and amount, and
  each of you picks up your own copy. The host's game picks the drop. If the host's game doesn't have that enemy (it isn't
  loaded there), the guest's game rolls its own after 3 seconds.
- **Enemy health bar:** a thin bar over an enemy once it's hurt, by you or your friend, fading a few seconds after the last
  hit. Since you share the enemy's health, both your hits show. Turn it off in the Co-op menu > Settings > Enemy health.

**Fixed from the playtest**
- **The Duke and story characters:** the mod no longer brings them out itself; the game does at its own story step (the
  Duke stood invisible, in his cutscene too).
- **Key doors:** a key used in one game opens the door in the other (the castle's ring door took the key from both bags
  and stayed shut).
- **The lantern puzzle's hidden wall:** opens for both of you (it looked open but stayed solid).
- **Lit fires, solved puzzles, broken windows:** show in the other game within a second.
- **Enemies your friend kills:** play their own death in your game (the castle cellar's enemies didn't crumble to ash).
- **The handcuff chase:** your story is no longer moved on while you still wear the cuffs (you stayed in cuffs after it).
- **Character heights:** Chris, Heisenberg and Rose are scaled to Ethan's height, so their hands meet drawers and taps.
- **Ethan after cutscenes:** his body no longer comes back over your chosen character.
- **The hand-bite lycan:** no longer invisible in one game (the mod brought it out itself; the cutscene does that now).
- **Your first-person friend sprinting:** their body now sprints with their legs (it played a walk while running).
- **Lycans standing idle during grabs and bites:** after a while of playing, the other game could show a grabbing
  lycan (and the player it held) in its idle instead of the grab. The timing between your two games now corrects itself
  within 10 seconds.
- **Your friend's body:** shown sooner after a load; guns you don't own (USM-AI, Dragoon, Gyrojet) and the karambit are
  shown and posed in their hands.
- **Connection:** messages no longer arrive late because of a busy file (about 6 errors a second in the playtest log).

**Not fixed yet:** the inventory (Tab) sometimes not opening (its cause isn't found; the log now records more about it),
the Gyrojet's rocket in the other game (only its muzzle flash shows), and the crash in the first lycan siege (its crash
file hasn't arrived). Not tested: an enemy's ash death seen live, and the village's
doorways past the castle.

**Who needs it:** update both. If one of you still has v0.5.17, the game says your versions differ.

**Not in this version:** parties of 3 or 4, and the DLC.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show both players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed by the owner.
