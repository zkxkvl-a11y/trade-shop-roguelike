#!/usr/bin/env bash
set -euo pipefail
SHOP_GODOT_VERSION=4.7.2
SHOP_TOOL_ROOT="${RUNNER_TEMP:-/tmp}/hanmok-godot-${SHOP_GODOT_VERSION}"
mkdir -p "$SHOP_TOOL_ROOT"
SHOP_GODOT="$SHOP_TOOL_ROOT/godot"
if [[ -n "${GODOT_BIN:-}" ]] && "$GODOT_BIN" --version | grep -q '^4\.7\.2\.'; then
  ln -sfn "$GODOT_BIN" "$SHOP_GODOT"
elif command -v godot >/dev/null && godot --version | grep -q '^4\.7\.2\.'; then
  ln -sfn "$(command -v godot)" "$SHOP_GODOT"
elif [[ ! -x "$SHOP_GODOT" ]]; then
  curl -fLsS --retry 3 "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip" -o "$SHOP_TOOL_ROOT/engine.zip"
  echo "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  $SHOP_TOOL_ROOT/engine.zip" | sha256sum -c - >&2
  unzip -qo "$SHOP_TOOL_ROOT/engine.zip" -d "$SHOP_TOOL_ROOT"
  mv "$SHOP_TOOL_ROOT/Godot_v4.7.2-stable_linux.x86_64" "$SHOP_GODOT"
  chmod +x "$SHOP_GODOT"
fi
"$SHOP_GODOT" --version | grep -q '^4\.7\.2\.'
SHOP_TEMPLATES="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
if [[ ! -f "$SHOP_TEMPLATES/web_nothreads_release.zip" ]]; then
  curl -fLsS --retry 3 "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz" -o "$SHOP_TOOL_ROOT/templates.tpz"
  echo "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  $SHOP_TOOL_ROOT/templates.tpz" | sha256sum -c - >&2
  mkdir -p "$SHOP_TEMPLATES" "$SHOP_TOOL_ROOT/extract"
  unzip -qo "$SHOP_TOOL_ROOT/templates.tpz" 'templates/web*' -d "$SHOP_TOOL_ROOT/extract"
  cp "$SHOP_TOOL_ROOT"/extract/templates/web* "$SHOP_TEMPLATES/"
fi
mkdir -p assets/fonts
if [[ ! -f assets/fonts/NotoSansKR.ttf ]]; then
  curl -fLsS --retry 3 'https://raw.githubusercontent.com/google/fonts/b38c5c93af322c45f633e17ac440ec1e6c94d489/ofl/notosanskr/NotoSansKR%5Bwght%5D.ttf' -o assets/fonts/NotoSansKR.ttf
fi
echo '194018e6b2b293a7964f037b25c0249ce1418bc9ab3c971060a03aa57861e252  assets/fonts/NotoSansKR.ttf' | sha256sum -c - >&2
printf '%s\n' "$SHOP_GODOT"
