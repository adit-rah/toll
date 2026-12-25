#!/bin/bash
# Copies the exported model artifact, the parity fixtures and the rebuild fixture from datascience/
# into the SleepModel package (model spec, section 2)
# for the extensions, which never link the model (#140). With --check, changes nothing and fails if
# any copy differs, which CI runs so the app never ships numbers the reference didn't produce.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
from="$root/datascience/artifacts"
pkg="$root/ios/Packages/SleepModel"
artifact="$from/sleep-model.v2.json"
pairs=(
  "$artifact:$pkg/Sources/SleepModel/Resources/sleep-model.v2.json"
  "$from/fixtures.jsonl:$pkg/Tests/SleepModelTests/Fixtures/fixtures.jsonl"
  "$from/rebuild.json:$pkg/Tests/SleepModelTests/Fixtures/rebuild.json"
)
status=0
check() {
  if ! cmp -s "$1" "$2"; then
    echo "out of sync: ${2#"$root"/} (run ios/scripts/sync-model.sh)" >&2
    status=1
  fi
}
for pair in "${pairs[@]}"; do
  src="${pair%%:*}" dst="${pair#*:}"
  if [ "${1:-}" = "--check" ]; then check "$src" "$dst"; else cp "$src" "$dst"; fi
done

exit $status
