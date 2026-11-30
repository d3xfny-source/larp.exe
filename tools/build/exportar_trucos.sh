#!/usr/bin/env bash
# Arma TRAMPAS.EXE (menú externo de trucos, D-044) para Linux y Windows en
# build/trucos/. Es un proyecto de Godot aparte (carpeta trucos/). No se sube a
# los Releases ni va en los zips del juego: es solo para ti.
#
# Uso: tools/build/exportar_trucos.sh [ruta de Godot]
# Necesita Godot 4.7.2 y sus plantillas de exportación (como exportar.sh).
set -euo pipefail

GODOT="${1:-${GODOT:-godot}}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT/trucos"

VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
echo "Exportando TRAMPAS.EXE $VERSION con $GODOT"

rm -rf "$ROOT/build/trucos"
mkdir -p "$ROOT/build/trucos/linux" "$ROOT/build/trucos/windows"
"$GODOT" --headless --import
"$GODOT" --headless --export-release "Linux" "$ROOT/build/trucos/linux/TRAMPAS.EXE.x86_64"
"$GODOT" --headless --export-release "Windows" "$ROOT/build/trucos/windows/TRAMPAS.EXE.exe"
ls -la "$ROOT"/build/trucos/*/
