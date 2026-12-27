#!/bin/bash
# night_split.sh (dev only) <results folder>: the installed package once more, split screen on the test copies, then the whole check (night3.sh)
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
( export COOP8_PACK=1; bash whole_chain.sh "add" "new continue"; python -I -X utf8 start_pair.py --down | tail -1 ) > "$O/package.txt" 2>&1
( bash split_all.sh ) > "$O/split_copies.txt" 2>&1
( bash three_menu.sh; export COOP8_THREE=1; timeout 400 python -I -X utf8 -u t_three_start.py; python -I start_pair.py --down | tail -1 ) > "$O/three_menu.txt" 2>&1
bash night3.sh "$O/night" > "$O/night.txt" 2>&1
echo "== package"; grep "FAIL\|^split\|^PASS [0-9]" "$O/package.txt" | cut -c1-260; echo "== copies"; grep "FAIL\|Traceback\|[0-9]/[0-9]*$\|^PASS split" "$O/split_copies.txt" | cut -c1-260
echo "== three menu"; tail -12 "$O/three_menu.txt" | cut -c1-260; cat "$O/night/summary.txt" | cut -c1-600
