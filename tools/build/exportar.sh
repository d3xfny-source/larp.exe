#!/usr/bin/env bash
# Arma las builds de LARP.EXE para Linux y Windows en build/ (D-036).
#
# Uso: tools/build/exportar.sh [ruta de Godot]
# Necesita Godot 4.7.2 y sus plantillas de exportación instaladas
# (Editor > Administrar plantillas de exportación, o el .tpz oficial en
# ~/.local/share/godot/export_templates/4.7.2.stable/).
set -euo pipefail

GODOT="${1:-${GODOT:-godot}}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
echo "Exportando LARP.EXE $VERSION con $GODOT"

# Godot no exporta docs/ (tiene .gdignore): la ventana de créditos lee esta copia.
mkdir -p data/creditos
cp docs/CREDITOS.md data/creditos/CREDITOS.md

rm -rf build
mkdir -p build/linux build/windows
"$GODOT" --headless --import
"$GODOT" --headless --export-release "Linux" build/linux/LARP.EXE.x86_64
"$GODOT" --headless --export-release "Windows" build/windows/LARP.EXE.exe

for platform in linux windows; do
	cp docs/jugar-con-amigos.md "build/$platform/COMO_JUGAR_CON_AMIGOS.md"
	(cd build/$platform && zip -qr "../LARP.EXE-$VERSION-$platform.zip" .)
done
ls -la build/*.zip
