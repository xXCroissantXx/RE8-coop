#!/usr/bin/env bash
# uninstall-linux.sh: removes village-coop on Linux / SteamOS (same as: bash install-linux.sh --uninstall).
exec bash "$(dirname "${BASH_SOURCE[0]}")/install-linux.sh" --uninstall "$@"
