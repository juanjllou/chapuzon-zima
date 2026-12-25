#!/bin/bash
# Compila Chapuzon en este Mac. Solo necesita las herramientas de Apple: xcode-select --install
#   ./compilar.sh            compila y deja entrega/Chapuzon.zip
#   ./compilar.sh pruebas    corre las pruebas de la lógica
#   ./compilar.sh instalar   compila, instala en Aplicaciones y abre la app
set -euo pipefail
R="$(cd "$(dirname "$0")" && pwd)"
F="$R/Sources"
ID=co.myzima.chapuzon
MODO="${1:-compilar}"
case "$MODO" in compilar|pruebas|instalar) ;; *) echo "Uso: ./compilar.sh [pruebas|instalar]"; exit 2 ;; esac
xcrun --find swiftc >/dev/null 2>&1 || { echo "Faltan las herramientas de Apple. Corre: xcode-select --install"; exit 1; }

compila() {      # $1 = programa (Chapuzon o pruebas)
  local D="$R/build/$1" OPC
  mkdir -p "$D/mc"
  OPC=(-swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" -module-cache-path "$D/mc")
  xcrun swiftc "${OPC[@]}" -wmo -enable-testing -parse-as-library -emit-library -static -emit-module \
    -module-name ChapuzonCore "$F"/ChapuzonCore/*.swift -o "$D/libChapuzonCore.a" -emit-module-path "$D/ChapuzonCore.swiftmodule"
  xcrun swiftc "${OPC[@]}" -wmo -module-name "$1" -I "$D" -L "$D" -lChapuzonCore "$F/$1"/*.swift -o "$D/$1"
}

if [ "$MODO" = pruebas ]; then compila pruebas; exec "$R/build/pruebas/pruebas"; fi

compila Chapuzon
# Se arma y se firma fuera del proyecto: en Documentos o Escritorio, iCloud agrega etiquetas que codesign rechaza.
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
APP="$TMP/Chapuzon.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$R/entrega"
cp "$R/build/Chapuzon/Chapuzon" "$APP/Contents/MacOS/Chapuzon"
cp "$R/recursos/Info.plist" "$APP/Contents/Info.plist"
cp "$R/recursos/Chapuzon.icns" "$APP/Contents/Resources/Chapuzon.icns"
cp -R "$R/web" "$APP/Contents/Resources/web"
xattr -cr "$APP"
codesign --force --options runtime -s - --identifier "$ID" "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" "$R/entrega/Chapuzon.zip"
echo "Lista: $R/entrega/Chapuzon.zip"

if [ "$MODO" = instalar ]; then
  DESTINO="${DESTINO:-/Applications}/Chapuzon.app"
  pkill -f "^$DESTINO/Contents/MacOS/Chapuzon" || true      # solo la copia que se va a reemplazar
  if [ -e "$DESTINO" ]; then    
    rm -rf "$DESTINO"
  fi
  ditto "$APP" "$DESTINO"
  codesign --verify --strict "$DESTINO"
  [ -n "${SIN_ABRIR:-}" ] || open "$DESTINO"
  echo "Instalada: $DESTINO"
fi
