#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."

if [[ $# != 1 || ! -f "$1" ]]; then
  echo 'Usage: tool/build_production_android.sh /absolute/path/to/google-services.json' >&2
  exit 2
fi
if [[ ! -f android/key.properties ]]; then
  echo 'Set the team release signing configuration in android/key.properties first.' >&2
  exit 2
fi
package_id="${ORG_GRADLE_PROJECT_peerLendProductionApplicationId:-com.peerlend.app}"
if [[ "$package_id" == com.example.peer_lend ]]; then
  echo 'Production and development application IDs must differ.' >&2
  exit 2
fi
configuration=$(mktemp --suffix=.json)
trap 'rm -f "$configuration"' EXIT
python3 tool/production_firebase_config.py "$1" "$package_id" "$configuration"
flutter build apk --release --flavor production --dart-define-from-file="$configuration"
