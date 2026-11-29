# Co-op sessions: public, friends only, invite only (design)

Date: 2026-11-29. Status: approved by the owner ("Approve", same day). Extends
`2026-11-29-coop-in-game-menus-design.md` (the co-op page in the game's own menus).

## Why

The owner: "add a matchmaking session with the ability to have a public, friends-only and invite-only options".
Today a player joins a Steam friend who runs the mod ("Join a friend", by SteamID over Valve's relay). There is no
way to find a stranger to play with, and no way to keep a game to the friends you choose.

## Goals

- The host opens a **session** that is **Public** (anyone with the mod finds it), **Friends only** (the host's
  Steam friends find it), or **Invite only** (nobody finds it; the host invites friends).
- The co-op page finds sessions (friends' first, then public ones) and shows received invites; joining one puts the
  two games together the usual way (the joiner drops in at the host's point).
- Two players per session (the mod is two-player).

## Non-goals / anti-goals

- No server of our own; nothing leaves Steam.
- A guest's save never moves the host's game (the join's forward-only rule stays).
- A session nobody can leave, or a stranger staying after the host ends the session: a failure.

## Approaches

- **A. Steam lobbies (chosen).** `ISteamMatchmaking` from the game's own `steam_api64.dll` (it exports the 38
  matchmaking functions, `ISteamUtils_IsAPICallCompleted` / `GetAPICallResult` for results, and
  `ISteamFriends_GetFriendGamePlayed`; no manual callback dispatch, so nothing that needs Steam callbacks).
  Public lobbies are listed with a filter on our own metadata (mod, version); friends-only and private are Steam's
  own lobby types.
- B. Rich presence only (what "Join a friend" uses): visible to friends only, so no public list. Rejected.
- C. A matchmaking server of our own: hosting, privacy. Rejected.

## Design

- **Lobby**: `CreateLobby(type, 2)` (Private 0 / FriendsOnly 1 / Public 2), metadata `coop8` = `1`, `ver` = the
  mod's version, `host` = the host's Steam name, `chapter`, `mode` (first / third person). Only sessions with
  `coop8 = 1` and the same `ver` are listed.
- **Host**: the lobby's owner is the session's host (overrides coop8_join.lua's "played alone longer" pick). While
  the lobby has a second member, the host's CoopNet links to that member (the existing Steam P2P transport); when the
  member leaves, the link ends. Leaving the session closes the lobby and the link.
- **Finding**: public lobbies from `RequestLobbyList` (filters: `coop8`, `ver`, a free slot, worldwide); friends'
  sessions from their rich presence (`coop_re8_lobby` = the lobby id, set by every host) and
  `GetFriendGamePlayed`. Friends first.
- **Invites**: the host picks online friends who run the mod; the invite goes through Steam (`InviteUserToLobby`)
  and through the mod (`coop_re8_to` rich presence, as today, with the lobby id), and shows under "Invites" in the
  friend's co-op page. Village's Steam library can't hand Steam's own invite event to the mod, hence the second way.
- **Joining**: `JoinLobby`; once in, the guest's CoopNet links to the owner and the usual join runs (same chapter:
  the guest catches up; behind: told to play on; ahead: told to load a save from the host's chapter).
- **Menus** (the co-op page in the game's main menu and pause menu): Host a session (Public / Friends only /
  Invite only), Find a session, Invites (n), and in a session: the host's Start lines (main menu), Invite a friend,
  Leave session. The pause menu's page also keeps today's settings.
- **Change to the menus design**: "Start: Chapter (test)" is dropped (the playtest showed the scripted chapter jump
  loads the story without the map).

## Limits

- Both bot copies run on one Steam account: hosting, metadata, listing and the menus can be tested on the bots; a
  second player joining over Steam only with two accounts (the owner and the friend).
- A public session shares the host's world with a stranger; the host ends it with Leave session.
