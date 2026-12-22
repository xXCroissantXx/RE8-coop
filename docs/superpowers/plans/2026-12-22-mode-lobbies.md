# A lobby per game mode: plan

Spec: docs/superpowers/specs/2026-12-22-mode-lobbies-design.md. Test first, each step; no commit (this copy isn't a repository).

1. **Session word** (CoopNet.cs): `session data game <story|rose|merc N>` -> lobby data -> `game=` in coopnet_session.txt. Test: cstest
   `game_in_state`.
2. **Which game** (coop8_lobby.lua): `coop8_lobby_game_parse(text) -> { kind, stage }`, `coop8_lobby_game_text(g)`,
   `coop8_lobby_game()`, `coop8_lobby_set_game(kind, stage)` (host, at the menu), `coop8_lobby_look()`. Reset when the session ends.
3. **Unlocks** (coop8_mercs.lua): `coop8_mercs_known()` -> { chars = {4 bool}, stages = {12 bool} } or nil, kept in coop8_mercs.json;
   `coop8_mercs_stage_name(i)`, `coop8_mercs_chars()`, `coop8_mercs_char()`, `coop8_mercs_set_char(key)`.
4. **Pages**: title, rows, card, lists for each mode; What to play, Stage, Your character pages. Test: snip/t_lobby_modes.lua.
5. **Start** (coop8_mercs.lua): `coop8_mercs_start(stage)` for the host; a guest's follow uses the picked character;
   `coop8_mercs_way` knows "start as". Test: t_mercs_lobby.py (two games, guest as Chris, no character screen).
6. **Bodies**: Rose for everyone in her mode; Lady Dimitrescu's look. Test: t_lobby_modes and a screenshot of four.
7. Existing tests moved to the new way in, full suites, review, notes.

Review focus: the host changes the mode while a guest is Ready; a guest without the expansion; unlocks unknown; a session ending in the
middle; an older remembered pick that is locked now.
