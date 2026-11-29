# Easy installer: everything in the package, updates in place (design)

Date: 2026-11-29. Status: approved by the owner ("Go ahead", same day). Small change: short design.

## Why

The owner: "make the installer as easy as possible, package it with everything needed, and when they have an older
version it's just updated with the new installer". The friend should get from download to playing with one
double-click, and later versions should install over older ones with nothing to think about.

## Today (v0.4)

- Windows players install Microsoft's .NET 10 runtime by hand (the installer only warns). Linux already puts it in
  the game's Proton prefix.
- REFramework is downloaded at install time from a GitHub nightly release; nightly builds are removed after a while.
- Updating keeps the settings, but asks for the friend's SteamID every time and needs internet.

## Approaches

- **A. A zip / tar per platform with everything inside, Install.cmd (chosen).** REFramework's pinned build, its C#
  add-on and the .NET runtime travel in the package, checked by the same hashes; no downloads while installing.
- B. One self-extracting .exe: rejected; unsigned installers trip Windows SmartScreen and antivirus tools.
- C. Keep downloading at install time: rejected; needs internet, breaks when the nightly build is removed, and .NET
  stays a manual step on Windows.

## Design

- Packages: `village-coop-v<ver>.zip` (Windows: Install.cmd, Uninstall.cmd, install-village-coop.ps1) and
  `village-coop-v<ver>-linux.tar.gz` (install-linux.sh, uninstall-linux.sh), each with the mod, README, INSTALL.txt,
  licences and a `bundled/` folder: REFramework.zip and csharp-api.zip (nightly-01433, SHA-256 pinned as today) and
  .NET 10.0.15 for Windows x64 from Microsoft (the installer .exe on Windows, the zip on Linux; SHA-512 from
  Microsoft's release metadata). The build script fetches them into a git-ignored cache and checks the hashes; no
  binaries in git. THIRD-PARTY.txt names REFramework (MIT, praydog) and .NET (MIT, Microsoft) with their sources.
- Windows install: find the game, refuse while it runs; say "Installing" or "Updating v<old> -> v<new>"; REFramework
  from `bundled/` (another dinput8.dll: the one question left, as today); .NET 10 missing -> Microsoft's installer runs
  (`/install /passive /norestart`, one Windows permission prompt), then checked again; the mod's files copied;
  `coop8_*.lua` files an older version had and this one doesn't are removed; settings kept; no SteamID question
  (`-FriendId` stays for those who want it); `reframework/data/village-coop-version.txt` written. Run from inside the
  zip without unzipping: says to Extract All first.
- Linux: the same (bundled REFramework and .NET, update message, cleanup, no SteamID question); the Steam launch option
  stays a manual step (not testable without a Linux machine).
- Uninstall: as today, plus the version file.

## Builder's calls

- Tests on copies of a game folder (a folder with a stand-in re8.exe): fresh install, update from a v0.3-shaped
  install (old files, a friend's id in the settings, an obsolete script), uninstall; the .NET installer step is
  checked with a dry-run switch, never run for real by the tests.
- Release as v0.4.1 (the mod itself is unchanged apart from its version line).
