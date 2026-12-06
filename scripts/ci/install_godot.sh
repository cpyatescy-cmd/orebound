#!/usr/bin/env bash
set -euo pipefail

VERSION="${GODOT_VERSION:-4.7.2}"
BASE="https://github.com/godotengine/godot/releases/download/${VERSION}-stable"
BIN_NAME="Godot_v${VERSION}-stable_linux.x86_64"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/${VERSION}.stable"

if ! command -v unzip >/dev/null 2>&1; then
  sudo apt-get update
  sudo apt-get install -y unzip
fi

mkdir -p /tmp/orebound-godot "${TEMPLATE_DIR}"

if [ ! -x "/tmp/orebound-godot/${BIN_NAME}" ]; then
  curl -fsSL "${BASE}/${BIN_NAME}.zip" -o /tmp/orebound-godot/godot.zip
  unzip -q -o /tmp/orebound-godot/godot.zip -d /tmp/orebound-godot
  chmod +x "/tmp/orebound-godot/${BIN_NAME}"
fi

if [ ! -f "${TEMPLATE_DIR}/version.txt" ]; then
  curl -fsSL "${BASE}/Godot_v${VERSION}-stable_export_templates.tpz" -o /tmp/orebound-godot/templates.tpz
  rm -rf /tmp/orebound-godot/templates
  unzip -q -o /tmp/orebound-godot/templates.tpz -d /tmp/orebound-godot/templates
  cp -f /tmp/orebound-godot/templates/templates/* "${TEMPLATE_DIR}/"
fi

sudo ln -sf "/tmp/orebound-godot/${BIN_NAME}" /usr/local/bin/godot
godot --headless --version
