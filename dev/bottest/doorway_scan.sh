#!/bin/bash
# doorway_scan.sh <out folder> <chapter>... (dev only): each chapter started in both games, its folders and doorways listed
cd "$(dirname "$0")"; mkdir -p "$1"; o=$1; shift
for ch in "$@"; do bash fresh.sh > "$o/$ch.txt" 2>&1; python -I -X utf8 main_pair.py $ch >> "$o/$ch.txt" 2>&1; python -I -X utf8 v8bots.py lua B "@snip/_doorway_scan.lua" >> "$o/$ch.txt" 2>&1; done
