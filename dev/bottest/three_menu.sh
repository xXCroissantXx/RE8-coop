#!/bin/bash
# three test games at the main menu with this folder's scripts (2026-12-22): A the network's host, B and C its guests
cd "$(dirname "$0")"
export COOP8_THREE=1
python -I start_pair.py --down | tail -1
(python -I title_only.py A | tail -1) & (sleep 6; python -I title_only.py B | tail -1) & (sleep 12; python -I title_only.py C | tail -1) & wait
