#!/bin/bash
# tough_bosses.sh <results folder> [much|more] ["mech dragon urias miranda"] (dev only): bosses whose health stops at a form's end, fought with the enemy strength
# setting on (~35 min): Heisenberg's mech, Lady Dimitrescu's dragon form, Urias, Miranda's end. The setting goes back to normal after.
cd "$(dirname "$0")"; O="$1"; M="${2:-much}"; mkdir -p "$O"
setting() { python -I - "$1" <<'P'
import json, sys
for d in ("C:/RE8-coop-test", "C:/RE8-coop-test2"):
    p = d + "/reframework/data/coop8_menu.json"
    s = json.load(open(p, encoding="utf-8")); s["enemies"] = sys.argv[1]
    json.dump(s, open(p, "w", encoding="utf-8"), indent=4)
P
}
ONLY="${3:-mech dragon urias miranda}"
wants() { [[ " $ONLY " == *" $1 "* ]]; }
seen() { grep -h "coop8_tough\] enemies" /c/RE8-coop-test/re2_framework_log.txt /c/RE8-coop-test2/re2_framework_log.txt | cut -c40-120 | sort | uniq -c | tr '\n' '|'; }
trap 'setting normal' EXIT
setting "$M"
if wants mech; then bash mech_all.sh > "$O/mech.txt" 2>&1; { echo "mech: $(grep "FAIL\|^MECH\|END" "$O/mech.txt" | tail -4 | cut -c1-200 | tr '\n' '|')"; seen; echo; } >> "$O/summary.txt"; fi
if wants dragon; then bash dragon_run.sh dragon_tough > /dev/null 2>&1; { echo "dragon: $(grep "FAIL\|PASS\|Trace" results/bosses/dragon_tough.txt | tail -6 | cut -c1-200 | tr '\n' '|')"; seen; echo; } >> "$O/summary.txt"; fi
for b in urias miranda; do wants $b || continue; bash bosses_rest.sh $b > "$O/$b.txt" 2>&1; { echo "$b: $(tail -8 "$O/$b.txt" | cut -c1-200 | tr '\n' '|')"; seen; echo; } >> "$O/summary.txt"; done
cat "$O/summary.txt"
