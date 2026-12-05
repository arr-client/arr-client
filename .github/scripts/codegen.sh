#!/usr/bin/env bash
set -euo pipefail
test_helpers=true
if [ "${1:-}" = --no-test-helpers ]; then test_helpers=false; fi
for pubspec in packages/*/pubspec.yaml packages/modules/*/pubspec.yaml apps/*/pubspec.yaml; do
  [ -f "$pubspec" ] || continue
  if [ -f "$(dirname "$pubspec")/l10n.yaml" ]; then
    (cd "$(dirname "$pubspec")" && flutter gen-l10n)
  fi
  if grep -qE '^[[:space:]]+build_runner:' "$pubspec"; then
    (cd "$(dirname "$pubspec")" && dart run build_runner build)
  fi
  if "$test_helpers" && [ -d "$(dirname "$pubspec")/drift_schemas" ]; then
    (cd "$(dirname "$pubspec")" &&
      dart run drift_dev schema generate drift_schemas/ test/storage/generated/)
  fi
done
if "$test_helpers"; then
  cp tool/gen_large_library.dart apps/arr_client/integration_test/support/large_library.g.dart
fi
