#!/bin/bash
# doorway_find.sh <out file> <chapter>... (dev only)
cd "$(dirname "$0")"; o=$1; shift; for ch in "$@"; do bash fresh.sh > /dev/null 2>&1; python -I -X utf8 -u doorway_find.py $ch >> "$o" 2>&1; done
