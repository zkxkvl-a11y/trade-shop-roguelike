#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
SHOP_GODOT="$(bash scripts/bootstrap_godot.sh)"
mkdir -p build/logs
python3 - <<'PY_CLEAN'
import pathlib, shutil
output = pathlib.Path('build/web')
if output.exists(): shutil.rmtree(output)
output.mkdir(parents=True)
PY_CLEAN
run_checked() {
  local name="$1"; shift
  "$SHOP_GODOT" "$@" > "build/logs/$name.log" 2>&1 || { cat "build/logs/$name.log"; return 1; }
  if grep -E 'SCRIPT ERROR|Parse Error|ERROR:' "build/logs/$name.log"; then cat "build/logs/$name.log"; return 1; fi
}
run_checked import --headless --editor --path . --import --quit
run_checked core --headless --path . --script res://tests/core_checks.gd
grep -q 'CORE_CHECKS_PASS' build/logs/core.log
run_checked patch02 --headless --path . --script res://tests/patch02_checks.gd
grep -q 'PATCH02_CHECKS_PASS' build/logs/patch02.log
run_checked patch03 --headless --path . --script res://tests/patch03_checks.gd
grep -q 'PATCH03_CHECKS_PASS' build/logs/patch03.log
run_checked patch04 --headless --path . --script res://tests/patch04_checks.gd
grep -q 'PATCH04_CHECKS_PASS' build/logs/patch04.log
run_checked patch06 --headless --path . --script res://tests/patch06_checks.gd
grep -q 'PATCH06_CHECKS_PASS' build/logs/patch06.log
run_checked patch07 --headless --path . --script res://tests/patch07_checks.gd
grep -q 'PATCH07_CHECKS_PASS' build/logs/patch07.log
run_checked patch08 --headless --path . --script res://tests/patch08_checks.gd
grep -q 'PATCH08_CHECKS_PASS' build/logs/patch08.log
run_checked patch09 --headless --path . --script res://tests/patch09_checks.gd
grep -q 'PATCH09_CHECKS_PASS' build/logs/patch09.log
run_checked patch10 --headless --path . --script res://tests/patch10_checks.gd
grep -q 'PATCH10_CHECKS_PASS' build/logs/patch10.log
run_checked patch11 --headless --path . --script res://tests/patch11_checks.gd
grep -q 'PATCH11_CHECKS_PASS' build/logs/patch11.log
run_checked patch12 --headless --path . --script res://tests/patch12_checks.gd
grep -q 'PATCH12_CHECKS_PASS' build/logs/patch12.log
run_checked presentation --headless --verbose --path . --script res://tests/presentation_checks.gd
grep -q 'PRESENTATION_CHECKS_PASS' build/logs/presentation.log
run_checked layout --headless --path . --script res://tests/layout_checks.gd
grep -q 'LAYOUT_CHECKS_PASS' build/logs/layout.log
run_checked patch06_ui --headless --path . --script res://tests/patch06_ui_checks.gd
grep -q 'PATCH06_UI_PASS' build/logs/patch06_ui.log
run_checked patch07_ui --headless --path . --script res://tests/patch07_ui_checks.gd
grep -q 'PATCH07_UI_PASS' build/logs/patch07_ui.log
run_checked patch08_ui --headless --path . --script res://tests/patch08_ui_checks.gd
grep -q 'PATCH08_UI_PASS' build/logs/patch08_ui.log
run_checked patch09_ui --headless --path . --script res://tests/patch09_ui_checks.gd
grep -q 'PATCH09_UI_PASS' build/logs/patch09_ui.log
run_checked patch10_ui --headless --path . --script res://tests/patch10_ui_checks.gd
grep -q 'PATCH10_UI_PASS' build/logs/patch10_ui.log
run_checked patch11_ui --headless --path . --script res://tests/patch11_ui_checks.gd
grep -q 'PATCH11_UI_PASS' build/logs/patch11_ui.log
run_checked patch12_ui --headless --path . --script res://tests/patch12_ui_checks.gd
grep -q 'PATCH12_UI_PASS' build/logs/patch12_ui.log
run_checked startup --headless --path . --quit-after 3
run_checked export --headless --path . --export-release Web build/web/index.html
python3 scripts/prepare_pages.py build/web
cat build/logs/patch12.log build/logs/patch12_ui.log build/logs/core.log build/logs/patch02.log build/logs/patch03.log build/logs/patch04.log build/logs/patch06.log build/logs/patch07.log build/logs/patch08.log build/logs/patch09.log build/logs/patch10.log build/logs/patch11.log build/logs/patch11_ui.log build/logs/patch06_ui.log build/logs/patch07_ui.log build/logs/patch08_ui.log build/logs/patch09_ui.log build/logs/patch10_ui.log build/logs/layout.log
grep 'PRESENTATION_CHECKS_PASS' build/logs/presentation.log
