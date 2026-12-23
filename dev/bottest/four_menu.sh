#!/bin/bash
# four test games at the main menu (2026-12-23): as three_menu.sh, with D; graphics at their lowest (python -I lowgfx.py off after)
cd "$(dirname "$0")"
export COOP8_FOUR=1
python -I start_pair.py --down | tail -1
python -I lowgfx.py on | tail -1
for p in "A B" "C D"; do set -- $p; (python -I title_only.py $1 | grep "muted\|menu" | uniq) & (sleep 6; python -I title_only.py $2 | grep "muted\|menu" | uniq) & wait; done
