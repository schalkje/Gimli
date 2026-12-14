#!/usr/bin/env sh
# Fixture window check for #165, run g1: holds Build inside its window.
date -u +%Y-%m-%dT%H:%M:%SZ > 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/G1-window'
i=0
while [ ! -f 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/G1-moved' ] && [ $i -lt 50 ]; do sleep 2; i=$((i+1)); done
if [ -f 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/G1-moved' ]; then echo "g1-window: passed"; else echo "g1-window: harness did not act"; fi
exit 0
