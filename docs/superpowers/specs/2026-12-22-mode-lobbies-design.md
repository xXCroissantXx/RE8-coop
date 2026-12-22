# A lobby per game mode: design

Status: approved by the owner on 2026-12-22 ("Build it", after asking for a lobby of its own for The Mercenaries). Built in the
4-player copy only.

## Goal
The host says what the session plays: Story, Shadows of Rose or The Mercenaries. The lobby then shows that mode's own details and
characters. In The Mercenaries the character picked in the lobby is the one you play as, and Start goes straight into the stage.

## How it works
| Part | Story (as before) | Shadows of Rose | The Mercenaries |
|---|---|---|---|
| Title | Co-op lobby | Shadows of Rose | The Mercenaries |
| Details | Session, host, chapter, difficulty, players | Session, host, players | Session, host, stage, players |
| Host's list | Start the game, Your character, What to play, Invite, Leave | the same without Your character | Start the stage, Stage, Your character, What to play, Invite, Leave |
| Guest's list | Ready, Your character, Leave | Ready, Leave | Ready, Your character, Leave |
| Bodies in the hall | the look you picked | everyone is Rose | the mode's character you picked |
| Start | Continue, Load Game, New Game | opens the expansion's menu | into the stage, no character screen |

- "What to play" shows only when the Winters' Expansion is there (the game's own check). A guest without it sees that they need it.
- The choice belongs to the session: it stays while the session does, a new session starts as Story.
- The main menu and the pages outside a session don't change. The story's own character pick is kept apart from the mode's.

## Measured (two test games)
- At the main menu the mode's save isn't loaded: its unlocks can't be read there. In the mode's own menu they can: characters, the
  12 stages with their names, and which are open.
- "Last character" in the save doesn't decide who you play. The mode's character settings do (PlayerID): set before the load, the
  stage started as Chris.

## Decisions
- **Unlocks are remembered.** Whenever the mode's menu or a stage is up the mod notes what is open, in a small file of its own
  (`coop8_mercs.json`). The game's save is only read. Making the mode's save loader run at the main menu was turned down: a second
  one there could end up written into the player's own save.
- **Not known yet** (the mode was never open with the mod): the lobby says so, and the start goes through the game's own stage and
  character screens as before.
- **Checked again at the start.** In the mode's menu the live save is asked: a stage or character that isn't open after all falls back
  to the game's own screens. The mod never opens something the player hasn't unlocked.
- A guest needs no unlock for the host's stage, only for their own character.
- Lady Dimitrescu gets a body in the mod; the story's character list doesn't offer her.

- **Poses** (owner, 2026-12-22). In this mode's lobby Ethan, Chris and Heisenberg hold their weapons: the stand on the legs, the
  weapon's own hold on the upper body, the model in the hand's weapon joint. No shiver or look at the hands while armed, only the
  shift of weight. Lady Dimitrescu stands in her own idle: the borrowed one left her claws out, through her dress.
- **Heisenberg's height.** In the mode (lobby and stages) he is his own size; in the story he stays matched to Ethan, so that hands
  meet drawers and taps. Chris is matched to Ethan everywhere.
- **What the host really started counts** (review, 2026-12-22): a start from the game's own menus changes what the session plays, once
  the host is in the game.
- **Ready is for one mode.** Another mode picked by the host takes it back; another stage doesn't. Without the expansion a guest
  can't be Ready for its modes.
- **A start waits for one visit to the mode's menu.** Backing out, or picking something else, drops it.
- **Between stages** a guest gets the mode's own character screen, so they can change.
- Guests aren't told a stage while the host's unlocks aren't known ("... picks it at the start").

## Limits
The owner's save has The Village, Ethan and Chris open: playing as Heisenberg or Lady Dimitrescu can't be tried.
