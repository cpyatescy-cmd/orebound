#!/usr/bin/env python3
"""Increment the Orebound alpha version and update release markers."""

from __future__ import annotations

import re
import sys
from pathlib import Path


def read(path: str) -> str:
    return Path(path).read_text(encoding="utf-8")


def write(path: str, text: str) -> None:
    Path(path).write_text(text, encoding="utf-8")


def main() -> int:
    explicit = len(sys.argv) > 1 and sys.argv[1].strip() != ""
    project = read("project.godot")
    match = re.search(r'config/version="([^"]+)"', project)
    if not match:
        print("Could not find config/version in project.godot", file=sys.stderr)
        return 1
    old = match.group(1)
    if explicit:
        new = sys.argv[1].strip()
        if not re.match(r"^\d+\.\d+[A-Za-z0-9.]*$", new):
            print(f"Version '{new}' is not a valid version string", file=sys.stderr)
            return 1
    else:
        version_match = re.match(r"^(.*?)(\d+)$", old)
        if version_match:
            new = f"{version_match.group(1)}{int(version_match.group(2)) + 1}"
        elif re.match(r"^.*(alpha|beta|rc)$", old, re.IGNORECASE):
            # Base milestones such as 0.4alpha start their numbered series.
            new = f"{old}1"
        else:
            print(f"Version '{old}' does not end in a number", file=sys.stderr)
            return 1

    for path in [
        "project.godot",
        "scripts/autoloads/game.gd",
        "scripts/world/main.gd",
        "README.md",
        "docs/MOBILE.md",
        "VERSION",
    ]:
        text = read(path)
        write(path, text.replace(old, new))

    presets = read("export_presets.cfg")
    presets = presets.replace(f'version/name="{old}"', f'version/name="{new}"')
    presets = presets.replace(f'application/short_version="{old}"', f'application/short_version="{new}"')
    presets = re.sub(r"version/code=(\d+)", lambda m: f"version/code={int(m.group(1)) + 1}", presets, count=1)
    presets = re.sub(
        r'application/version="(\d+)"',
        lambda m: f'application/version="{int(m.group(1)) + 1}"',
        presets,
        count=1,
    )
    write("export_presets.cfg", presets)

    changelog_path = "docs/CHANGELOG.md"
    changelog = read(changelog_path)
    marker = "# Changelog\n\n"
    if explicit:
        heading = f"## {new} — alpha release"
        if "## Unreleased" in changelog:
            changelog = changelog.replace("## Unreleased", heading, 1)
        else:
            changelog = changelog.replace(marker, marker + heading + "\n\n", 1)
    else:
        section = f"## {new} — weekly release\n\nAutomated weekly build.\n\n"
        if marker in changelog:
            changelog = changelog.replace(marker, marker + section, 1)
        else:
            changelog = section + changelog
    write(changelog_path, changelog)
    print(new)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
