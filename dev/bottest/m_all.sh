#!/bin/bash
# every test of The Mercenaries, each on fresh games and from where it starts: bash m_all.sh <results folder> [names]
cd "$(dirname "$0")"; O="$1"; shift; mkdir -p "$O"; ONLY=" $* "
run() { n="$1"; from="$2"; shift 2; [ "$ONLY" != "  " ] && [[ "$ONLY" != *" $n "* ]] && return
  bash fresh.sh | tail -1 >> "$O/fresh.txt"
  [ "$from" = stage ] && timeout 150 python -I -u t_mercs_start.py > "$O/$n.start.txt" 2>&1
  timeout 420 python -I -u "$@" > "$O/$n.txt" 2>&1; echo "$(date +%T) $n: $(tail -1 "$O/$n.txt" | cut -c1-150)" >> "$O/summary.txt"; }
run areas stage t_mercs_areas.py
run end stage t_mercs_end.py
run things stage t_mercs_things.py
run menus stage t_mercs_menus.py
run follow stage t_mercs_follow.py
run own stage t_mercs_own.py
run whole stage t_mercs_whole.py
run review menu t_mercs_review.py start again keys left loading twice ended press apart own home
run stale_other menu t_mercs_stale.py other
run stale_quit menu t_mercs_stale.py quit
run rose_lobby menu t_rose_lobby.py
echo ALL >> "$O/summary.txt"; cat "$O/summary.txt"
