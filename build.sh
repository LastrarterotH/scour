#!/bin/bash
# Compila The Eliminator y la instala en /Applications.
#   ./build.sh            compila e instala
#   ./build.sh --local    compila y deja la app en .build/ sin instalar
set -e
cd "$(dirname "$0")"

# El SDK más nuevo de las Command Line Tools puede ser más reciente que el compilador:
# se prueba del más nuevo al más viejo hasta encontrar uno que sirva.
sdk=""
for candidato in MacOSX26.5.sdk MacOSX26.sdk MacOSX15.4.sdk MacOSX15.sdk MacOSX.sdk; do
    ruta="/Library/Developer/CommandLineTools/SDKs/$candidato"
    if [ -d "$ruta" ] && echo 'print(1)' | swiftc -sdk "$ruta" -typecheck - >/dev/null 2>&1; then
        sdk="$ruta"; break
    fi
done
[ -n "$sdk" ] || { echo "No encontré un SDK de macOS compatible con este compilador."; exit 1; }

app=".build/The Eliminator.app"
rm -rf "${app:?}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

echo "Compilando con $(basename "$sdk")…"
swiftc -swift-version 5 -O -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift Fuentes/Interfaz/*.swift \
    -o "$app/Contents/MacOS/The Eliminator"

if [ ! -f AppIcon.icns ] && [ -f icono.swift ]; then
    ./icono.sh
fi
[ -f AppIcon.icns ] && cp AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>The Eliminator</string>
    <key>CFBundleDisplayName</key><string>The Eliminator</string>
    <key>CFBundleExecutable</key><string>The Eliminator</string>
    <key>CFBundleIdentifier</key><string>local.the-eliminator</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>2.0</string>
    <key>CFBundleVersion</key><string>2</string>
    <key>CFBundleDevelopmentRegion</key><string>es</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSHumanReadableCopyright</key><string>Elimina apps del Mac sin dejar rastro.</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSAppleEventsUsageDescription</key><string>The Eliminator pide la contraseña de administrador para quitar lo que las apps dejan en zonas del sistema.</string>
</dict>
</plist>
PLIST

codesign --force --options runtime --sign - "$app" >/dev/null 2>&1
echo "Lista: $app"

if [ "$1" = "--local" ]; then exit 0; fi

destino="/Applications"
[ -w "$destino" ] || destino="$HOME/Applications"
mkdir -p "$destino"
pkill -x "The Eliminator" 2>/dev/null || true
rm -rf "${destino:?}/The Eliminator.app"
cp -R "$app" "$destino/"
echo "Instalada en $destino/The Eliminator.app"
