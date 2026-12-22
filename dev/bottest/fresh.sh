#!/bin/bash
# both test games restarted, at the main menu (~40 s)
cd "$(dirname "$0")"
python -I start_pair.py --down | tail -1
(python -I title_only.py A | tail -1) & (sleep 6; python -I title_only.py B | tail -1) & wait
