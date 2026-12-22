# The co-op lobby: who's in the session, standing in the menu's field

Status: draft for the owner's approval (2026-12-21). Owner's words are quoted; "my call" marks what I filled in.

## Intent

Before a co-op game starts, the main menu's Co-op page should feel like a lobby: you see who is in your session,
as the characters they picked, standing in the game's own scene, and you start together once everyone is ready.
The owner asked for "the names of the people in your lobby ... before you start the game", then "one line per
player, with their character and view", then a live scene "with the characters shown with an idle animation", and
gave a reference picture (another game's co-op lobby: the lobby's details and actions in a column on the left, the
player's character standing large in the scene, the name and "NOT READY" above the head). Chosen by the owner:
the menu's own field as the scene (2026-12-21, the castle isn't in that scene), a Ready step before the host starts.

## Goals

- At the main menu, while you're in a session (hosting or joined), the Co-op page is the lobby:
  - **Left column:** the title "Co-op lobby", the session's details (its type, the host's chapter, the host's
    difficulty when known, "Players n/m"), then the actions. The game's menu list shows there, moved to the left; the
    game's big VILLAGE logo is hidden while the lobby shows (my call).
  - **The field:** everyone in the session stands in the menu's own scene (the field by the scarecrow), as the
    character they picked (COOP8_LOOKS: Ethan, Chris in each outfit, Rose, Heisenberg), each playing that character's
    stand clip, centre and right of the screen, side by side, large (about full height of the screen, as in the
    reference), facing about toward the camera. Room for 4 (sessions hold 2 today; see Non-goals).
  - **Over each head:** their Steam name, a view icon (a picture: first person or third person) and their status:
    "Host", "Ready" or "Not ready". Attached to the body (the owner's HUD style: minimal, attached to the world).
- **Ready:** a guest's lobby has a "Ready" line that toggles Ready / Not ready. The host is always ready. The host's
  "Start the game..." opens Continue / Load Game / New Game as before when everyone is ready; while someone isn't,
  it says who ("Waiting for FriendName") and offers "Start anyway" (my call: the host is never locked out by a guest
  who walked away).
- **Your character** is a lobby line: the existing character pick (coop8_menu.lua) opened from the lobby; your body in
  the field changes to the pick.
- **Every game knows every member's character, view and ready state**, through the Steam session (below), within
  about a second of a change. A member whose data hasn't arrived stands as Ethan with only their name, until it does.
- **F9's Session page in play** keeps working as now; it gains nothing from this design beyond the session details
  it already shows (the field exists only at the main menu).

## Non-goals

- Parties of 3 or 4: sessions stay 2 members (CoopSession creates lobbies of 2). The lobby's layout and data are
  made for up to 4 so the 4-player project can switch it on, and a dev-only way to stand 4 bodies checks the layout.
- The DLC's modes.
- A view of the castle (it isn't in the menu's scene; loading a real map behind the menu was set aside).
- Portraits in rows (dropped: the characters stand full size in the field). A picture of the chapter (only if the
  game's own image for it turns up; otherwise the chapter is text).
- Anything the reference shows that village-coop has no use for (loadout, store).

## Anti-goals (failure even if it works)

- The game's main menu changed or broken when not in a session, or after leaving one: the list back where it was,
  the logo back, no bodies left in the scene, nothing kept between frames that the game frees.
- A friend pulled into a game while not ready, unless the host chose "Start anyway".
- A hitch or a stall at the menu: the characters' files load in the background (below); never thousands of files
  asked for at once (that stalled the game's loader for good in 2026-11-30's tests).
- Anything on screen-edges (the owner's HUD rule): the tags sit over the bodies.

## Constraints and facts (measured on the bots, 2026-12-21)

- **The menu's scene:** MainMenu folder, MainMenuEnv (Fjord, Farm, Meetingplace, Terrain, Scarecrow) and one of
  MainMenu_Morning / Day / Evening / Night. The camera (MainCamera, AppResident) sits at the menu Ethan pl9000's place
  (55.66, -34.82, 112.96), fov 63. A body standing about (52.6, -36.4, 111.2), facing the camera, showed in the field,
  lit by the scene, in the grass (spike: snip/scratch only).
- **Building a body at the main menu works** with the friend body's recipe (coop8_ghost.lua build_ghost: meshes and
  materials by path, ComputeSkinning, Motion with a TreeLayer and DynamicMotionBank, the bank and joint map by path,
  TreeLayer.changeMotion with 6 parameters, stand clip 10). **The files aren't loaded at the main menu**: a body built
  at once had no joints and never got them; asked for first (sdk.create_resource, held), they loaded within a few
  seconds and a body built then played its stand clip (EndFrame 290, frame moving). So: ask for a character's files,
  wait until a probe object with its first mesh has joints (as coop8_ghost.lua's mesh_loaded / LOOK_WAIT), then build.
- **Pictures in the menu:** via.gui.png.createPngTexture(System.Byte[]) gives a PngTexture; via.gui.Texture
  .setPngTexture shows it. A new via.gui.Texture (sdk.create_instance) added with addChild to a row of the menu's list
  (via.gui.SelectItem 'si_list', 380x40, children HitArea, sg_shadow, tex_line, m_name) showed, placed by set_Position
  and set_Size. Read the PNG with io.open(name, "rb") from reframework/data (fs.read stops at a zero byte). A new
  element must have a name no sibling has (a second "coop8_spike" was refused: addChild false).
- REFramework in this game has no imgui image calls (no load_texture): pictures go through the game's GUI.
- Game safety rules (memory and SYNC_STATUS.md): only the mod's own objects are animated (never a game-owned
  character's motion banks); Single parameters get floats; arrays through coop8_elements; per-frame placement before
  LateUpdateBehavior with the load guard; script reloads append handlers (tie them to GEN); errors in
  on_pre_application_entry aren't logged (pcall and log). coop8_ghost.lua is at the 200-local limit: new code goes in
  a new script.
- Line endings per file (README LF, coop8_lobby LF, coop8_menu LF, CoopNet.cs as it is); a new coop8_*.lua goes in
  both installers' file lists, and new data files too.

## Approaches considered

1. **How each game learns the others' character, view and ready state.**
   - *Steam lobby member data* (picked): each game sets its own keys on the session (SetLobbyMemberData) and reads
     every member's (GetLobbyMemberData), polled with the member list CoopSession already reads once a second. Works
     for any number of members and for strangers in a Public session; no new message on the link.
   - *A message over the mod's link:* only between linked games, only once linked, and the link is pairwise (harder
     for 4). Set aside.
2. **How the lobby is drawn.**
   - *The game's own list for the actions, moved left; the game's GUI for the pictures; text in the game's font*
     (picked): input, cursor, sounds and pad keep working as now (coop8_gamemenu.lua's pages). The header and the head
     tags' text: the game's GUI if a via.gui.Text can be given the menu's font, otherwise the mod's drawn text as
     coop8_marker.lua draws names (draw.text with the game-like font); the view icon is a via.gui.Texture either way.
     The builder picks per element after a quick check; the look should match the menu's own text.
   - *A whole new screen of the mod's own:* new input handling, cursor and sounds to rebuild. Set aside.
3. **The bodies.**
   - *A new script (coop8_stage.lua) with its own small builder,* reading COOP8_LOOKS (parts, scale, lift, bank,
     chain, facial) so each character looks as the friend's body does in play, without that body's streaming,
     weapons and event layers (picked). Several bodies at once.
   - *Reusing the friend body (coop8_ghost.lua's G):* one body only, tied to the link's samples, and the file is at
     the local limit. Set aside.

## The data (CoopNet.cs, CoopSession)

- New command lines from Lua: `session me <key> <value>` sets our member data (keys `look` = COOP8_LOOKS key,
  `view` = `fps` | `tps`, `ready` = `1` | `0`, `ver` = the mod's version). Sent on joining or hosting, and again on
  any change.
- Status: one line per member in coopnet_status.txt (or the session status the Lua already reads):
  `member=<steamid> <name> <host 0|1> <look> <view> <ready>` ("-" for a key not set yet), in the lobby's member
  order. Lua's coop8_session() gains `members_list`.
- Leaving or a new session clears our member data with it (Steam drops it with the membership).
- The 2-member cap stays (Non-goals).

## Ready rules

- A guest starts Not ready on joining. "Ready" toggles. The host's tag says "Host".
- The host's "Start the game..." checks every member's ready: all ready → the page of starts (Continue, Load Game,
  New Game, as the game offers them, unchanged behaviour). Otherwise the page shows "Waiting for <names>" and
  "Start anyway", which opens the same starts.
- A guest who joins while the host is already in play is unchanged (drops in as now): the Ready step is only for
  starting from the main menu together.
- A member with an older mod (no `ready` key) counts as not ready; the version warning already shows.

## Settled after the builder check (my calls, for the owner to check)

- **The lobby is the main menu while you're in a session.** Arriving at the main menu in a session (hosting, joining,
  coming back from a game still in it, accepting an invite) opens the lobby by itself. The bodies and tags stand
  while you're at the main menu in a session, on any page; Back from the lobby gives the game's own list with the
  bodies still there. Leaving the session, or starting a game, removes them.
- **Every start from the main menu goes through the Ready check**, the game's own Continue / Load Game / New Game
  lines included (today any of them sends `lobbystart` to the guest, coop8_lobby.lua's jump hook): while a guest isn't
  ready, the host's start shows "Waiting for <names>" and "Start anyway" first (a pre-hook on the menu's handlers,
  as the Co-op line's own).
- **Ready is checked again at the moment of the start.** The `lobbystart` event carries whether the host chose
  "Start anyway"; a guest's game that isn't ready at that moment stays at the menu unless it does (its tag says so
  in the host's game: "Not ready").
- **Ready resets to Not ready** whenever a game starts and on every return to the main menu: each start is readied
  for again.
- **The view icon shows each player's own setting** (the game's first / third person setting at the menu, what
  Continue and Load Game play in). On a New Game every guest still takes the host's view (approved 2026-12-20), and
  the lobby has no view line of its own; the hint on the host's New Game says so, as now.
- CoopSession's member read raises its change count on member-data changes too (today only on the member count or
  the peer), and a `diff` member key carries the host's difficulty when the host's save says it.

## What's left to the builder

- The exact standing spots, spacing, facing and the camera-relative framing for 1 to 4 bodies (centre-right, not under
  the list), checked on the bots in each of the menu's times of day (Morning / Day / Evening / Night); the ground
  height there (measured, or a ray down).
- Whether the header and tags use the game's GUI text or the mod's drawn text (approach 2), and the font size.
- The two view icons' drawing (shown to the owner before they go in) and where the PNGs live (a coop8 folder under
  reframework/data, installed with the mod).
- The lobby list's order and wording within the Goals (Ready first for a guest; Start the game first for the host).
- Where the game's list and logo are, how they're moved and hidden, and how they're put back on leaving the lobby,
  a reload, or going into the game.
- Tests: Lua checks on the bots (two bots in one session at the main menu: bodies built for both members, tags, the
  ready toggling and the host's wait / start anyway, a character change, leaving removes everything and the menu is
  as the game had it, a script reload in the lobby), a dev-only stand of 4 bodies for the layout, and screenshots
  for the owner.
