#!/bin/zsh
# Builds dist/Zlyva.saver from the ZlyvaSaver dynamic library and signs it ad hoc.
set -euo pipefail
cd "${0:A:h}/.."

swift build -c release --product ZlyvaSaver
library="$(swift build -c release --show-bin-path)/libZlyvaSaver.dylib"
bundle=dist/Zlyva.saver

rm -rf "$bundle"
mkdir -p "$bundle/Contents/MacOS"
cp "$library" "$bundle/Contents/MacOS/Zlyva"
cat > "$bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.zlyva.saver</string>
    <key>CFBundleName</key><string>Zlyva</string>
    <key>CFBundleDisplayName</key><string>Zlyva</string>
    <key>CFBundleExecutable</key><string>Zlyva</string>
    <key>CFBundlePackageType</key><string>BNDL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>27.0</string>
    <key>NSPrincipalClass</key><string>ZlyvaSaverView</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$bundle"
echo "Built $bundle"
