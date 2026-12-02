#!/bin/zsh
# Compila e empacota o Captura.app em ./build
# Uso: ./build.sh            → só compila
#      ./build.sh --install  → compila, instala em /Applications e abre
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.0"
BUILD_NUMBER="3"

swift build -c release

APP="build/Captura.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Captura "$APP/Contents/MacOS/Captura"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Captura</string>
  <key>CFBundleDisplayName</key><string>Captura</string>
  <key>CFBundleIdentifier</key><string>app.captura.mac</string>
  <key>CFBundleExecutable</key><string>Captura</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Captura ${VERSION}</string>
</dict>
</plist>
PLIST

# Assina com o certificado local "Captura Local Signing" (mantém a permissão de Gravação de Tela
# entre recompilações). Sem ele, usa assinatura ad hoc.
IDENTITY=$(security find-identity -p codesigning | awk '/"Captura Local Signing"/ {print $2; exit}')
if [[ -n "$IDENTITY" ]]; then
  codesign --force --sign "$IDENTITY" "$APP"
else
  echo "Aviso: certificado 'Captura Local Signing' não encontrado; usando assinatura ad hoc."
  codesign --force --sign - "$APP"
fi
echo "Pronto: $(pwd)/$APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x Captura 2>/dev/null || true
  sleep 1
  rm -rf /Applications/Captura.app
  cp -R "$APP" /Applications/Captura.app
  open /Applications/Captura.app
  echo "Instalado em /Applications/Captura.app"
fi
