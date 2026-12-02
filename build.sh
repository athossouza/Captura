#!/bin/zsh
# Compila e empacota o Captura.app em ./build
# Uso: ./build.sh            → só compila
#      ./build.sh --install  → compila, instala em /Applications e abre
#      ./build.sh --release  → compila e gera build/release/Captura-<versão>-macOS.zip para publicar
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.2"
BUILD_NUMBER="6"

# Binário universal: roda em Macs com chip Apple (arm64) e com Intel (x86_64).
# Compila cada arquitetura separadamente e junta com lipo (não precisa do Xcode completo).
SLICES=()
for ARCH in arm64 x86_64; do
  swift build -c release --triple "${ARCH}-apple-macosx14.0"
  SLICES+=(".build/${ARCH}-apple-macosx/release/Captura")
done
mkdir -p build
lipo -create "${SLICES[@]}" -output build/Captura-universal

APP="build/Captura.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
mv build/Captura-universal "$APP/Contents/MacOS/Captura"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Traduções (inglês e português)
cp -R Resources/*.lproj "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Captura</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>pt-BR</string></array>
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

if [[ "${1:-}" == "--release" ]]; then
  mkdir -p build/release
  ZIP="build/release/Captura-${VERSION}-macOS.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"
  echo "Pacote: $(pwd)/$ZIP"
fi
