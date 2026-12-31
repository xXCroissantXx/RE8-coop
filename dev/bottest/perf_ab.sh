#!/bin/bash
# perf_ab.sh (dev only): what the mod costs per frame, an older release against this folder, turn by turn on fresh games (~12 min).
#   git archive v0.6.3 | tar -x -C <folder>; bash perf_ab.sh <folder> <results folder>
NEW="$(cd "$(dirname "$0")" && pwd)"; OLD="$1/dev/bottest"; mkdir -p "$2"; R="$(cd "$2" && pwd)"
one() { # <old|new> <n> <test> <args>
  local d="$NEW"; [ "$1" = old ] && d="$OLD"
  cd "$NEW" && python -I start_pair.py --down | tail -1
  # scripts this version doesn't have mustn't stay in the test copies (they are put back at its next start)
  for g in /c/RE8-coop-test /c/RE8-coop-test2; do for f in cores mech press areas badges split hide blast; do
    [ -f "$d/../../reframework/autorun/coop8_$f.lua" ] || rm -f "$g/reframework/autorun/coop8_$f.lua"; done; done
  cd "$d" && { bash suite_setup.sh | tail -1; timeout 200 python -I -X utf8 $3 $4; } > "$R/$3_$1$2.txt" 2>&1
  echo "$(date +%T) $3 $1$2: $(grep "^  ALL" "$R/$3_$1$2.txt" | tr -s ' ' | tr '\n' '|')"
}
one old 1 profile.py 30; one new 1 profile.py 30; one old 2 profile.py 30; one new 2 profile.py 30
one old 1 perf_fight.py 20; one new 1 perf_fight.py 20
cd "$NEW" && bash fresh.sh | tail -1; ls /c/RE8-coop-test/reframework/autorun | grep -c coop8
