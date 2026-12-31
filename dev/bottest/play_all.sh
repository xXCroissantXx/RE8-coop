#!/bin/bash
# play_all.sh <tag> <chapter>:<max steps> ... (dev only): chapter after chapter played by the bots with the sweep; one line each in results/play/<tag>.txt. Stops before the next one when results/play/<tag>.stop exists
cd "$(dirname "$0")"; mkdir -p results/play; tag=$1; shift
for x in "$@"; do ch=${x%%:*}; n=${x##*:}; [ -e results/play/$tag.stop ] && break
    o=${tag}_${ch#Chapter}; bash play.sh $ch $n $o > /dev/null 2>&1
    echo "$(date +%T) $ch: $(grep -c '\] USED' results/play/$o.txt) used, $(grep -c '\] DIFF' results/play/$o.txt) diff, $(grep -c '\] STUCK' results/play/$o.txt) stuck, $(grep -c '\] ODD' results/play/$o.txt) odd, $(grep -c '\] MISS' results/play/$o.txt) miss | $(grep '^PLAYED' results/play/$o.txt | cut -c1-150)" >> results/play/$tag.txt; done
echo ALL-DONE >> results/play/$tag.txt
