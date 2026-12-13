#!/usr/bin/env bash
# Tests, builds both websites with the Firebase keys from firebase.env.json, and deploys them.
#   bash scripts/deploy_web.sh
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -f firebase.env.json ]; then
  echo "firebase.env.json is missing. Copy firebase.env.example.json and fill in the keys." >&2
  exit 1
fi
rm -rf build/unit_test_assets
flutter test
flutter build web --release --dart-define-from-file=firebase.env.json
flutter build web --release --dart-define-from-file=firebase.env.json --dart-define=OWNER=true -o build/owner
for i in 1 2 3; do
  if firebase deploy --only hosting; then exit 0; fi
  echo "Deploy failed, retrying ($i)..." >&2
done
exit 1
