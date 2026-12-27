# village-coop v0.7.1 (test build)

**A small update: an older save no longer gets another playthrough's Lei and weapons.** The fix was tested with the mod's real scripts in
a made-up game. **It hasn't been run in the real game yet**, so back up your saves before you update.

**Fixed**
- After a New Game, loading a save of an older playthrough gave that save the new game's Lei, weapons, upgrades and attachments, also
  when playing alone. Each playthrough now has its own record.

**Good to know**
- The first time you load a save made before this version, it keeps exactly what is in it. Lei and upgrades you got after that save aren't
  carried over that once.
- With several playthroughs, **Continue** may also keep just what is in the save. **Load Game** with the slot picked brings its record.
- A save that already got the wrong Lei or weapons, and was saved again since, isn't repaired.

**New in v0.7.0, if you come from an older version:** enemies that get tougher with more players, The Mercenaries' results, a vote to skip
cutscenes and sessions with a code. See [its notes](https://github.com/xXCroissantXx/RE8-coop/releases/tag/v0.7.0).

**Not checked yet**
- This version's fix in the real game: a New Game, then a save of an older playthrough.
- Joining with a code from another Steam account, and Steam connections between more than two players.
- A vote with three or four players, and tougher enemies in a fight with three or four.
- A controller on the pause menu's new pages.
- The tests' players can't die, use scripted damage in most boss fights, and move the story on by script where a step needs hands.
- The Mercenaries played as Heisenberg or Lady Dimitrescu; her claws may go through her dress on a friend's screen in a stage.

**Known problems**
- One friend's game crashed in the first lycan siege in earlier versions. The cause isn't known yet, so it may still happen.
- After a sprint, a third-person player stops about 1.3 m further on than a first-person one.
- With three or four players, one hit may rarely count twice.
- With four copies of the game open on one PC, a game often crashed while a Mercenaries area loaded. It never happened with three, and
  each of you has your own PC, so it isn't expected in a real session.

**Who needs it:** everyone in a session should update, so that you all have the same version. The mod tells you when your versions differ.

**If the game crashes**, please send `reframework_crash.dmp` from the game folder before you start it again.

**Back up your saves first**, as with every test build. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report. They show the players' Steam names and SteamIDs, and your game
folder's full path (which can include your Windows user name).

Written with Claude Code (Anthropic's Claude Opus 5.6), directed by the owner.
