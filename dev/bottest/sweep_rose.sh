# Shadows of Rose, chapter after chapter (dev only): both games fresh, the chapter's start, then its story walked by A.
#   bash sweep_rose.sh <results folder> <most steps> Chapter10_2_1 [Chapter10_2_2 ...]
cd "$(dirname "$0")"
out="$1"; steps="$2"; shift 2; mkdir -p "$out"
for ch in "$@"; do
  f="$out/$ch.txt"
  { date +%T; bash fresh.sh | tail -2; python -I -u ch10_pair.py "$ch" | tail -2
    CH=$ch SKIP=1 QUICK=1 timeout 540 python -I -u route_walk.py "$steps"; echo "walk exit $?"
    for c in A B; do echo "own press $c"; timeout 40 python -I v8bots.py lua $c "@snip/own_press.lua" | tail -n +2; done
    for g in 2 ""; do echo "log $g"; grep -a "coop8_enemies\] \(never\|not brought\)\|\[error\]\|attempt to" /c/RE8-coop-test$g/re2_framework_log.txt | sort | uniq -c | sort -rn | head -8 | cut -c1-220; done
    ls -la --time-style=+%m-%d_%H:%M /c/RE8-coop-test/reframework_crash.dmp /c/RE8-coop-test2/reframework_crash.dmp; date +%T; } > "$f" 2>&1
  echo "$ch: $(grep -c '^==' "$f") steps, $(grep -c 'STUCK' "$f") stuck, $(grep -c 'DIFFERS' "$f") differences, $(grep 'walk exit' "$f")"
done
