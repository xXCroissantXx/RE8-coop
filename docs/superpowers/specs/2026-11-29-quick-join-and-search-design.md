# Co-op line under Continue, Quick join, Search sessions (design)

Date: 2026-11-29. Status: built as the owner asked; this design was shown to them while it was built. Small change:
short design.

## Why

The owner, after trying v0.4's main menu: "make it so there's a quick join feature and also a search session to
choose a specific game to join. also can you move the co op to below the continue button". (The same message reported
the Co-op line opening the difficulty screen after the page closed: a bug, fixed separately.)

## Today (v0.4)

- The Co-op line is the main menu's last line (after Online Store).
- The Co-op page (no session): Host a session, Find a session, Invites, Join a friend, Back. Find a session searches
  (friends' sessions from their Steam presence, then public ones: same mod version, a free slot, worldwide, at most 20)
  and lists up to five, each "host - chapter" (friend / public / full); picking one joins it.

## Approaches

- **A. All in the menu scripts (chosen).** CoopNet's search already returns each session's host, chapter, first or third
  person, members and friend / public. Quick join is the same search, joining its first open result; the session list
  is the Find page with paging. No C# change, no new Steam calls.
- B. A Steam-side "quick match" in CoopNet (its own filters, join on the first result): rejected, it does what A does
  with more code in the plugin, and the page would still need its own feedback.

## Design

- **Co-op line**: the 4th line, right under Continue (above Options); with no Continue (no save), the first line. The
  game's own lines keep their order.
- **Co-op page (no session)**: Quick join, Search sessions, Host a session, Invites, Join a friend, Back.
- **Quick join**: searches, then joins the first open session of the list (friends' first, then public; full ones
  skipped). While it looks: "Looking for a session..." and Cancel. None open: "No open sessions right now", with Host a
  session, Search again and Back on that page.
- **Search sessions** (today's Find a session, renamed): every session found, in pages of what fits; each line "host -
  chapter" with friend / public / full, its help line first or third person. "More..." shows the next page when there
  are more, Search again, Back. Picking a line joins that session (full ones say so and stay).

## Builder's calls

- Paging resets to the first page on each new search; "More..." wraps to the first page after the last.
- A right click on a co-op page goes back, as on the game's own sub-screens (the difficulty choice's Back is a
  right click); found while fixing the owner's bug report of the same day.
- Tests with bot copies and a pretend search result (coop8_sessions_fake), real mouse / keys for the menu line's place.
