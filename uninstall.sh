#!/bin/sh
# Remove everything install.sh put in place.
launchctl bootout "gui/$(id -u)/local.aiusage.bar" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/local.aiusage.bar.plist" "$HOME/.local/bin/aiusage"
rm -rf "$HOME/Applications/AIUsageBar.app"
echo "Removed."
