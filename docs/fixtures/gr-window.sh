#!/usr/bin/env sh
# Fixture window check for #165, run gr: holds Build inside its window.
date -u +%Y-%m-%dT%H:%M:%SZ > 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/GR-window'
i=0
while [ ! -f 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/GR-moved' ] && [ $i -lt 50 ]; do sleep 2; i=$((i+1)); done
if [ -f 'C:/Users/jeroe/AppData/Local/Temp/claude/s/153445414074/scratchpad/fx/GR-moved' ]; then echo "gr-window: passed"; else echo "gr-window: harness did not act"; fi
exit 0
