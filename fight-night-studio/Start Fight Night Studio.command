#!/bin/sh
# macOS double-click launcher: opens the built app in your default browser.
cd "$(dirname "$0")" || exit 1
for f in deliverables/FightNightStudio-MadMotion.html FightNightStudio-MadMotion.html release/FightNightStudio.html FightNightStudio.html; do
  [ -f "$f" ] && exec open "$f"
done
echo "No build found. Run: npm install && npm run build"
