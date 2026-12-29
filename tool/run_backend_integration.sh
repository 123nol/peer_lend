#!/usr/bin/env bash
set -euo pipefail

export FIREBASE_EMULATORS_PATH="${FIREBASE_EMULATORS_PATH:-$HOME/.cache/firebase/emulators}"
firestore_jar="$FIREBASE_EMULATORS_PATH/cloud-firestore-emulator-v1.23.0.jar"
if [[ ! -f "$firestore_jar" ]]; then
  firebase setup:emulators:firestore
fi

export FIRESTORE_EMULATOR_HOST=127.0.0.1:28782
firestore_log=$(mktemp)
# Explicit loopback ports avoid the emulator's WebChannel bind failure in WSL.
java -jar "$firestore_jar" --project_id demo-peer-lend --host 127.0.0.1 \
  --port 28782 --webchannel_port 28783 --websocket_port 28784 \
  --rules firestore.rules >"$firestore_log" 2>&1 &
firestore_pid=$!

cleanup() {
  local status=$?
  if ((status != 0)); then
    cat "$firestore_log"
  fi
  kill "$firestore_pid" 2>/dev/null || true
  wait "$firestore_pid" 2>/dev/null || true
  rm -f -- "$firestore_log"
}
trap cleanup EXIT

for ((attempt = 0; attempt < 30; attempt++)); do
  if curl --silent --max-time 1 "http://$FIRESTORE_EMULATOR_HOST/" > /dev/null; then
    break
  fi
  kill -0 "$firestore_pid"
  sleep 1
done
curl --silent --show-error --max-time 3 "http://$FIRESTORE_EMULATOR_HOST/" > /dev/null
kill -0 "$firestore_pid"

firebase emulators:exec --only auth --project demo-peer-lend \
  "npm --prefix server run test:emulators"
