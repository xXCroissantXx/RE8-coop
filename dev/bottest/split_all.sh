#!/bin/bash
# split_all.sh (dev only): everything split screen on fresh split-screen games, into results/<name>.txt (~8 min)
cd "$(dirname "$0")"; export COOP8_SPLIT=pad,pad
P="python -I -X utf8"
timeout 115 bash fresh_split.sh pad,pad
timeout 90 $P t_split_sound.py; timeout 480 $P t_split_game.py new continue; timeout 200 $P t_split_pads.py; timeout 300 $P t_split_game.py rose; timeout 300 $P t_split_game.py merc
$P start_pair.py --down | tail -1
