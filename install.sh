#!/bin/bash
# Instala el servicio (LaunchAgent) y la app de configuración.
set -e
cd "$(dirname "$0")"
./build.sh
mkdir -p ~/.local/bin ~/Applications ~/Library/LaunchAgents
cp build/xiaomi-side-buttons ~/.local/bin/xiaomi-side-buttons
rm -rf ~/Applications/"Ratón Xiaomi.app"; cp -R "build/Ratón Xiaomi.app" ~/Applications/
PLIST=~/Library/LaunchAgents/com.local.xiaomi-side-buttons.plist
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.local.xiaomi-side-buttons</string>
  <key>ProgramArguments</key><array><string>$HOME/.local/bin/xiaomi-side-buttons</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardErrorPath</key><string>/tmp/xiaomi-side-buttons.log</string>
</dict></plist>
PL
launchctl bootout gui/$(id -u) "$PLIST" 2>/dev/null || true
launchctl bootstrap gui/$(id -u) "$PLIST"
open ~/Applications/"Ratón Xiaomi.app"
open -R ~/.local/bin/xiaomi-side-buttons
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
echo "Añade ~/.local/bin/xiaomi-side-buttons en Accesibilidad y en Monitorización de entrada."
