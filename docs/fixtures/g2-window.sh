#!/usr/bin/env sh
# Fixture window check for #165, run g2: holds Build inside its window.
date -u +%Y-%m-%dT%H:%M:%SZ > 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/G2-window'
i=0
while [ ! -f 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/G2-moved' ] && [ $i -lt 50 ]; do sleep 2; i=$((i+1)); done
if [ -f 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/G2-moved' ]; then echo "g2-window: passed"; else echo "g2-window: harness did not act"; fi
exit 0
