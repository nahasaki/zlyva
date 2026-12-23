#!/bin/zsh
# Builds Zlyva and installs it for the current user.
set -euo pipefail
cd "${0:A:h}/.."

Scripts/build-saver.sh
target="$HOME/Library/Screen Savers/Zlyva.saver"
mkdir -p "${target:h}"
rm -rf "$target"
cp -R dist/Zlyva.saver "$target"
# The system host keeps the old code loaded until it quits.
killall legacyScreenSaver 2>/dev/null || true
echo "Installed $target"
