#!/bin/bash
# both test games restarted as split-screen players 1 (A) and 2 (B), at the main menu: fresh_split.sh [inputs, "keyboard,pad"]
cd "$(dirname "$0")"
export COOP8_SPLIT="${1:-keyboard,pad}"
python -I -X utf8 start_pair.py --down | tail -1
(python -I -X utf8 title_only.py A | tail -1) & (sleep 6; python -I -X utf8 title_only.py B | tail -1) & wait
