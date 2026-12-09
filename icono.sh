#!/bin/bash
# Genera AppIcon.icns a partir de icono.swift.
set -e
cd "$(dirname "$0")"

sdk=""
for candidato in MacOSX26.5.sdk MacOSX26.sdk MacOSX15.4.sdk MacOSX15.sdk MacOSX.sdk; do
    ruta="/Library/Developer/CommandLineTools/SDKs/$candidato"
    if [ -d "$ruta" ] && echo 'print(1)' | swiftc -sdk "$ruta" -typecheck - >/dev/null 2>&1; then
        sdk="$ruta"; break
    fi
done

mkdir -p .build/icono.iconset
swiftc -swift-version 5 -sdk "$sdk" -target arm64-apple-macosx14.0 icono.swift -o .build/dibujar-icono
./.build/dibujar-icono .build/icono-1024.png
for t in 16 32 128 256 512; do
    sips -z $t $t .build/icono-1024.png --out ".build/icono.iconset/icon_${t}x${t}.png" >/dev/null
    doble=$((t * 2))
    sips -z $doble $doble .build/icono-1024.png --out ".build/icono.iconset/icon_${t}x${t}@2x.png" >/dev/null
done
mkdir -p docs
# Para la web se recorta la caja central de 824 (sin el margen de 100/1024 de la
# cuadrícula de macOS): allí el margen solo achica el dibujo. AppIcon.icns lo conserva.
sips -c 824 824 .build/icono-1024.png --out .build/icono-web.png >/dev/null
sips -z 512 512 .build/icono-web.png --out docs/icono.png >/dev/null
sips -z 64 64 .build/icono-web.png --out docs/favicon.png >/dev/null
iconutil -c icns .build/icono.iconset -o AppIcon.icns
echo "Ícono listo: AppIcon.icns"
