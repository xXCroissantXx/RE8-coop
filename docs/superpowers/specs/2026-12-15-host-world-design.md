# The guest loads the host's world: design

Approved by the owner 2026-12-15 ("Yes, build it"), after the bot test in `dev/re8_coop_map/other_mods.md`, "World loading,
tried": build it into the mod, with the guest's saving blocked while they are in the host's world.

**Why:** today a guest can only join from a save in the host's chapter, and their world is then patched step by step. With
the host's world loaded, both players start from the same one.

## Approaches

1. *Swap the save records in memory during one of the guest's own loads* (picked): no save file read or written, no account
   key, works with a live host. Proven on the bots.
2. *Send the host's save file*: writes into the guest's slots. Rejected.
3. *Keep patching step by step*: what the mod does now; stays as the fallback.

## What the players see

- **Joining from the main menu** (the session's host is playing): the guest's Continue now loads the host's world. While it
  is fetched: "Getting <host>'s world...". No answer, or a host in a scene for too long: the guest's own save, as before.
- **In the game**, a guest or joiner has "Load the host's world" in the F9 menu and the Session page, with a yes / no page.
  Never automatic in play: it ends the guest's current game.
- The guest keeps their own inventory, Lei, weapons, upgrades, files and records, as they are at that moment.
- **Saving is off for the guest** in the host's world: autosaves are dropped, the typewriter says so. Loading any own save,
  or going back to the title, ends it. Their saves stay as they were before joining.
- **Dying for real or Restart** there loads the host's world again (the newest copy), not the guest's old autosave.
- Settings: "Joining" = "The host's world" (default) / "My own save".

## How

- `coop8_hostworld.lua` (new): copier, host side, guest side, save block. `CoopNet.cs`: its own lane for one big text
  (deflated, quick packets of 1200 bytes, answered, sent again; no change to the other packets or to Version).
- Guest: event `worldask <stamp> <format>`, again every 5 s until something arrives. An older host never answers.
- Host: refuses with a reason when not in play, in a scene, or loading; else snapshot (2 ms), then writes the text a few ms
  per frame, and hands it to CoopNet.
- Guest: everything is read, checked and built before the loaded list is touched; any error leaves the guest's own load as
  it was. **The text comes from another PC:** types must fit the field they go in, sizes and counts are checked, unpacking is
  capped.
- The newest copy is refreshed every 5 minutes and when the guest goes down; with the host gone, from the guest's own game.

## Not in this version

Parties of 3 or 4 (friend 1 only), the DLC campaigns, the guest keeping story progress made in the host's world, a guest
with no save at all.

## Done when

Pure tests for the lane, the copier's checks and every decision; bot tests for joining from the menu, loading in play in
both views, a real death, going back to the own save, a lost link, and a host in a scene; the suite passes; saves unchanged.
