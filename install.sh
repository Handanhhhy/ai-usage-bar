#!/bin/sh
# Build and install (or update) the aiusage CLI, the menu bar app and its login item.
set -e
cd "$(dirname "$0")"
label=local.aiusage.bar
app="$HOME/Applications/AIUsageBar.app"
agent="$HOME/Library/LaunchAgents/$label.plist"
build=.build
mkdir -p "$build"

# Some Command Line Tools installs keep a stale module.modulemap that defines
# SwiftBridging twice and breaks every build. Hide it from the compiler.
set --
inc="$(xcode-select -p)/usr/include/swift"
if [ -f "$inc/module.modulemap" ] && [ -f "$inc/bridging.modulemap" ]; then
    : > "$build/empty.modulemap"
    cat > "$build/overlay.yaml" <<Y
{"version": 0, "case-sensitive": "false", "roots": [{"name": "$inc", "type": "directory", "contents": [
  {"name": "module.modulemap", "type": "file", "external-contents": "$PWD/$build/empty.modulemap"}]}]}
Y
    set -- -vfsoverlay "$build/overlay.yaml"
fi
swiftc -O -swift-version 5 "$@" -target "$(uname -m)-apple-macosx13.0" \
    Sources/*.swift -o "$build/AIUsageBar"

mkdir -p "$HOME/.local/bin" "$app/Contents/MacOS" "$HOME/Library/LaunchAgents"
install -m 755 aiusage "$HOME/.local/bin/aiusage"
launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
install -m 755 "$build/AIUsageBar" "$app/Contents/MacOS/AIUsageBar"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$label</string>
<key>CFBundleName</key><string>AIUsageBar</string>
<key>CFBundleExecutable</key><string>AIUsageBar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$app"

cat > "$agent" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$label</string>
<key>ProgramArguments</key><array><string>$app/Contents/MacOS/AIUsageBar</string></array>
<key>RunAtLoad</key><true/>
<key>LimitLoadToSessionType</key><string>Aqua</string>
</dict></plist>
P
# bootout returns before the old job is fully gone, so retry briefly.
for _ in 1 2 3 4 5; do
    launchctl bootstrap "gui/$(id -u)" "$agent" 2>/dev/null && { echo "Installed and running."; exit 0; }
    sleep 1
done
echo "Installed, but launchd did not start $label" >&2
exit 1
