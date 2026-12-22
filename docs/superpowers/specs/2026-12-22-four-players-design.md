# Parties of up to 4 players: design

Status: written 2026-12-22. Order agreed before: lobby, then 4 players, then the DLC.

## What it is for
One host and up to three guests play the main story together. Everyone sees everyone, shares the world, and can revive anyone.

## Rules
- **Two players: nothing changes.** With one friend linked every script runs the code it runs today. Sessions stay at 2 until the last stage has passed; the cap is one constant.
- **One host.** A session's owner decides: story answers, re-syncs, the world check, item rolls, who runs an enemy when players disagree. A guest never answers another guest.
- **A friend keeps their place.** Each friend has a slot (1-3) for as long as they're in the session. On a guest, slot 1 is always the host. Somebody leaving leaves a hole; nobody else's data is touched.
- **Parties of 3-4 need a session.** The older way of adding friends by Steam id stays for two.

## Approaches
1. **Swap the current friend (picked).** The body scripts keep their code; a function `coop8_ghost_use(k)` puts friend k's data in the variables the code already uses, runs it, and puts friend 1's back. Lua runs one thing at a time, so nothing sees it half way. Small change, and friend 1's path is the code already tested.
2. Load each script once per friend. Hooks, our own sends and our own body would run three times. Rejected.
3. A light stand-in body for friends 2 and 3. Most of the body code would be written twice and look worse. Rejected.

## How
| Part | Now | With 3-4 |
|---|---|---|
| Steam link | host to one guest | everyone to everyone, from the lobby's member list |
| Events | go to every friend, all dropped if from friend 2 or 3 | `h(text, from)`; "@>k text" goes to friend k alone |
| Body, weapons, Rose, name tag, blink | one friend | once for each friend, by the swap |
| Down and revive | the friend down too = both die | die only when nobody who could come is standing |
| Items handed over | broadcast | to one named friend |
| Host's world | sent to friend 1 | one transfer per guest |
| Enemies | the nearer of two runs it | the host says who runs each enemy |

## Stages (each ends with the full suites passing)
1. Plugin: links from the member list, slots that hold still, addressed events, test links with 3 games.
2. Receiving: samples, clocks, snapshots and events for each friend; `coop8_friend_pos(now, k)`, `coop8_host_pos`.
3. Bodies, weapons, name tags for friends 2 and 3.
4. Revive, story, joining and goals for each friend; only the host answers.
5. Items, doors, the world check, the host's world.
6. Enemies by the host's word, then the cap to 4 in a test build.

## Not in this
The DLC; a party without a session; the host leaving and the others going on.

## What can't be proved here
Real Steam links between 3-4 people. The bots prove the logic over local links.
