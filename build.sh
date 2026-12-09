#!/bin/bash
# Compila el servicio y la app de configuración (barra de menús).
set -e
cd "$(dirname "$0")"
mkdir -p build
swiftc -O src/Shared.swift src/main.swift -o build/xiaomi-side-buttons
# Requisito de firma estable: así macOS no pierde los permisos de Accesibilidad /
# Monitorización de entrada cada vez que recompilas.
codesign --force -s - -i xiaomi-side-buttons -r='designated => identifier "xiaomi-side-buttons"' build/xiaomi-side-buttons

APP="build/Ratón Xiaomi.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
swiftc -parse-as-library -O src/Shared.swift src/App.swift -o "$APP/Contents/MacOS/RatonXiaomi"
cat > "$APP/Contents/Info.plist" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Ratón Xiaomi</string>
<key>CFBundleExecutable</key><string>RatonXiaomi</string>
<key>CFBundleIdentifier</key><string>com.local.xiaomi-mouse-gui</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
codesign --force -s - "$APP"
echo "OK: build/xiaomi-side-buttons y $APP"
