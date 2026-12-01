# village-coop v0.5.2 (test build)

**Your real guns, whoever you play as.** Chris, Rose and Heisenberg used to hold their own weapons of the kind you
had in hand (Chris's handgun for your LEMI, Heisenberg's hammer for your knife, and no guns at all on Heisenberg). Now
every character holds the guns you really have, with their upgrades, and your stowed long gun is slung on their back:
in your friend's game and in your own third-person view.

**Rose's and Heisenberg's hair.** Their hair drew as pale, see-through white strands: the game colours it where it
builds them, and the mod builds them from the files. Rose's is now blonde and Heisenberg's dark brown, on your friend
and on yourself.

**A character pick that never came.** Once building a character's body had failed (seen in a test, after picks
changed very quickly), no later pick was built until the game restarted. Such a failure is now logged with where it
happened, and the next pick is built.

**Smoother.** Twice a second the mod looks at the world's props (doors, drawers, story props, crates, cages), and that
look could hold a frame up to 40 ms: a small stutter. It now remembers what it has already looked at and spreads the
rest over several frames (4-6 ms, now and then up to 18 ms).

**No console window.** REFramework's C# add-on opened a console window at every start, and closing it closed the game.
The installer now sets it to stay hidden (Insert > REFramework.NET > Show Console Window shows it again).

**Notes:** a test build, published for testing before the last full bot test run finished. The guns, hair and
character tests passed in the test games; the faster look at doors and props hasn't had its own tests run again, though
in the test games it raised no errors and doors, the crest gate, a barricade and a cage still followed between them.
If a door or drawer doesn't follow, say so. Both players should have v0.5.2. Send `re2_framework_log.txt` and
`reframework\data\coopnet_status.txt` with any report (they show your Steam name and SteamID, nothing else).

Written with Claude Code (Anthropic's Claude Opus 5.5), directed and playtested by the owner.
