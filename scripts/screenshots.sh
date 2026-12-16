#!/bin/zsh
# Renders the README screenshots into docs/images with invented data (DebugSampleData), default
# settings and English. Does not read or change the saved preferences.
set -euo pipefail
cd "${0:a:h}/.."
xcodegen generate >/dev/null
xcodebuild -project MacStats.xcodeproj -scheme MonitorApp -configuration Debug -derivedDataPath build \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual ENABLE_HARDENED_RUNTIME=NO build | grep -E "error:|BUILD" || true
out=$(mktemp -d)
# An argument overrides the saved preferences for this run only; {} means every default.
"build/Build/Products/Debug/Mac Stats.app/Contents/MacOS/Mac Stats" --render-snapshots "$out" --sample-data \
  -preferences.v1 "<7b7d>" -AppleLanguages "(en)" -AppleLocale en_US 2>/dev/null
mkdir -p docs/images
for name in window menubar-panel; do cp "$out/$name.png" docs/images/; done
# The scroll view renders taller than its content: cut the empty space below the cards.
sips -c 2180 2560 --cropOffset 1 0 docs/images/window.png >/dev/null
echo "Wrote docs/images (all renders: $out)"
