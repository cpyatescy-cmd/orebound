#!/usr/bin/env bash
set -euo pipefail

VERSION="${GODOT_VERSION:-4.7.2}"
BASE="https://github.com/godotengine/godot/releases/download/${VERSION}-stable"
TEMPLATE_DIR="${HOME}/Library/Application Support/Godot/export_templates/${VERSION}.stable"

mkdir -p /tmp/orebound-godot "${TEMPLATE_DIR}"

if [ ! -d /tmp/orebound-godot/Godot.app ]; then
  curl -fsSL "${BASE}/Godot_v${VERSION}-stable_macos.universal.zip" -o /tmp/orebound-godot/godot.zip
  unzip -q -o /tmp/orebound-godot/godot.zip -d /tmp/orebound-godot
fi

if [ ! -f "${TEMPLATE_DIR}/version.txt" ]; then
  curl -fsSL "${BASE}/Godot_v${VERSION}-stable_export_templates.tpz" -o /tmp/orebound-godot/templates.tpz
  rm -rf /tmp/orebound-godot/templates
  unzip -q -o /tmp/orebound-godot/templates.tpz -d /tmp/orebound-godot/templates
  cp -f /tmp/orebound-godot/templates/templates/* "${TEMPLATE_DIR}/"
fi

sudo ln -sf "/tmp/orebound-godot/Godot.app/Contents/MacOS/Godot" /usr/local/bin/godot
godot --headless --version
