#!/bin/bash
# Compila el núcleo junto con las pruebas y las corre.
# Las pruebas trabajan sobre carpetas temporales falsas: no tocan nada real del Mac.
set -e
cd "$(dirname "$0")"

sdk=""
for candidato in MacOSX26.5.sdk MacOSX26.sdk MacOSX15.4.sdk MacOSX.sdk; do
    ruta="/Library/Developer/CommandLineTools/SDKs/$candidato"
    if [ -d "$ruta" ]; then sdk="$ruta"; break; fi
done

mkdir -p .build
swiftc -swift-version 5 -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift Pruebas/main.swift -o .build/pruebas
./.build/pruebas
