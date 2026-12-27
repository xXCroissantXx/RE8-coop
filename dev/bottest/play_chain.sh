#!/bin/bash
# play_chain.sh (dev only, nobody at the PC): the installed package, split from the lobby and played: story, a drop-out and back, removed in play; Rose; Mercenaries
cd "$(dirname "$0")"; export COOP8_PACK=1; P="python -I -X utf8"
echo "== add"; timeout 300 $P t_split_add.py add
echo "== new continue"; timeout 560 $P t_split_game.py new continue
echo "== inplay"; timeout 500 $P t_split_add.py inplay
