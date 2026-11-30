# village-coop v0.4.5 (test build)

**Characters, done properly.** The co-op menu's **Your character** now has Ethan, **Chris** (in his coat, his tactical
gear, or with night vision), **Rose** (Shadows of Rose) and **Heisenberg**:

- **Their own body.** Each is built on their own skeleton, so they keep their own build (Chris and Heisenberg are
  taller than Ethan, Rose's legs are longer) and still move with the game's animations: walking, crouching, aiming,
  the knife, ladders, looking around. Before, the clothes were stretched over Ethan's skeleton, and parts that shared
  a name with Ethan's (Rose's jacket and hair) were pulled to where his are.
- **Their physics.** Chris's and Heisenberg's coats, their hair and Heisenberg's necklace, Rose's jacket, hood and
  hair swing as they move. The shoulders and arms bend with the game's own joint constraints, on Ethan too (his
  sleeves and shoulders folded when he raised an arm).
- **Their face.** Chris and Rose blink and move their faces with the game's own facial animation. Heisenberg's face
  stays still behind his glasses (the game has no idle face for him).
- **Their animations.** Chris and Rose walk, run, crouch and aim with their own animations from the game, and Chris
  uses his own knife moves (Ethan's were made for Ethan's build: aiming and knife swings went through Chris's body).
  A weapon they have no animations for uses Ethan's. Heisenberg moves with Ethan's (the game has his only in first
  person).
- **Their weapons.** The gun in your hand is drawn as your character's own of the same kind: Chris's handgun, rifle,
  sniper rifle, knife and grenade; Rose's handgun and shotgun; Heisenberg's sledgehammer for the knife (his guns don't
  show: his shots come from his hand). A kind they have none of (Chris with a shotgun) shows your own. Your stowed
  long gun is slung across your back, with its upgrades as you have them (not every part of the model).
- **You see yourself as them too**, in third person (your own guns as theirs as well). Your own character moves with
  the game's animations for you (Ethan's). In first person your view is as before.

**New: your Lei, weapons and upgrades are yours.** Lei and treasures lying around are each your own: you both find
every one, each in your own world (before, whoever picked one up first took it from the other). Each of you buys your
own upgrades. And the mod keeps a record of your Lei, your weapons and each weapon's upgrades and attachments, and
puts it back whenever you load a game (Continue or Load Game): when you join your friend's chapter, go back to your own
save, or load an older one, you have what you had. A New Game starts the record fresh. The game's own retry after a
death should keep the game's values (the Lei you'd picked up since comes back to the world, as in the game).

The other 30 characters of v0.4.4 are gone for now (owner's call: get these right first).

**Fixed:** "Chris" in v0.4.4 wasn't Chris (it was a third-person Ethan model with a different face).

**Notes:** a test build. Both players should have v0.4.5: a v0.4.4 friend's character shows here as Ethan if it isn't
one of these five, and v0.4.4 still takes Lei out of its world when you pick it up. Tested on two copies of the game on
one PC, one in first person and one in third: every character looked at from four sides in both games; the coats'
bones swing 16-47 degrees on a turn; each character's guns in hand and on the back in both games; a third-person game
seeing itself as its character; 18 quick character changes in each game with no errors; your Lei, an upgrade and a
weapon put back after loading a save that had none of them; loading a save with no engine errors; the in-game suite
(52 pass, 0 fail; the skipped ones need a fight, the main menu or a cage); the installers (80 checks). Not tried yet: a
retry after a death, weapon attachments being put back, and two real players. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).
