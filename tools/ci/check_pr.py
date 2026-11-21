#!/usr/bin/env python3
"""Comprueba las reglas de versionado de un pull request.

Reglas (ver docs/versionado.md):
  1. El título empieza con "[X.Y.Z] ".
  2. El changelog de la serie (docs/changelog/X.Y-*.md) tiene como primera
     entrada "## [X.Y.Z] - AAAA-MM-DD".
  3. project.godot tiene config/version="X.Y.Z".
  4. X.Y.Z es mayor que la versión de la rama base.

Uso en GitHub Actions: variables de entorno PR_TITLE y BASE_REF.
Uso local:  python3 tools/ci/check_pr.py "[0.1.2] Mi cambio" [rama_base]
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TITLE_RE = re.compile(r"^\[(\d+\.\d+\.\d+)\] \S")
VERSION_RE = re.compile(r'^config/version="([^"]*)"', re.MULTILINE)
ENTRY_RE = re.compile(r"^## \[(\d+\.\d+\.\d+)\] - (\d{4}-\d{2}-\d{2})\s*$", re.MULTILINE)


def parse(version: str) -> tuple[int, int, int]:
    major, minor, patch = (int(part) for part in version.split("."))
    return major, minor, patch


def project_version(text: str) -> str | None:
    match = VERSION_RE.search(text)
    return match.group(1) if match else None


def base_version(base_ref: str) -> str:
    for ref in (f"origin/{base_ref}", base_ref):
        result = subprocess.run(
            ["git", "show", f"{ref}:project.godot"],
            cwd=ROOT, capture_output=True, text=True,
        )
        if result.returncode == 0:
            return project_version(result.stdout) or "0.0.0"
    return "0.0.0"


def main() -> int:
    title = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("PR_TITLE", "")
    base_ref = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("BASE_REF", "main")
    errors: list[str] = []

    match = TITLE_RE.match(title)
    if not match:
        errors.append(
            f'El título del PR debe empezar con "[X.Y.Z] ", por ejemplo "[0.1.2] Mi cambio". Título actual: "{title}"'
        )
        version = None
    else:
        version = match.group(1)
        print(f"Versión del PR: {version}")

    godot_text = (ROOT / "project.godot").read_text(encoding="utf-8")
    godot_version = project_version(godot_text)
    if godot_version is None:
        errors.append('project.godot no tiene config/version="X.Y.Z" en la sección [application].')
    elif version and godot_version != version:
        errors.append(f'project.godot dice config/version="{godot_version}", pero el título del PR dice {version}.')

    if version:
        series = ".".join(version.split(".")[:2])
        candidates = sorted((ROOT / "docs" / "changelog").glob(f"{series}-*.md"))
        if not candidates:
            errors.append(f"No existe el changelog de la serie {series}: se espera docs/changelog/{series}-*.md.")
        elif len(candidates) > 1:
            errors.append(f"Hay más de un changelog para la serie {series}: {', '.join(c.name for c in candidates)}.")
        else:
            changelog_path = candidates[0]
            rel = changelog_path.relative_to(ROOT)
            print(f"Changelog de la serie: {rel}")
            entries = ENTRY_RE.findall(changelog_path.read_text(encoding="utf-8"))
            if not entries:
                errors.append(f'{rel} no tiene ninguna entrada con el formato "## [X.Y.Z] - AAAA-MM-DD".')
            else:
                if entries[0][0] != version:
                    errors.append(f"La primera entrada de {rel} es [{entries[0][0]}]; debe ser la de este PR, [{version}].")
                seen = [entry[0] for entry in entries]
                if seen.count(version) > 1:
                    errors.append(f"{rel} tiene la versión [{version}] repetida.")

    if version:
        previous = base_version(base_ref)
        print(f"Versión en {base_ref}: {previous}")
        if parse(version) <= parse(previous):
            errors.append(f"La versión {version} debe ser mayor que la de {base_ref} ({previous}).")

    if errors:
        print("\nEl PR no cumple las reglas de versionado (docs/versionado.md):")
        for error in errors:
            print(f"  - {error}")
        return 1

    print("\nTodo en orden: título, changelog y versión coinciden.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
