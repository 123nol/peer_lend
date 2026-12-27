#!/usr/bin/env bash
set -euo pipefail

driver_port=4444
driver_log=$(mktemp)
"${CHROMEDRIVER_EXECUTABLE:-chromedriver}" --port="$driver_port" >"$driver_log" 2>&1 &
driver_pid=$!

cleanup() {
  local status=$?
  if ((status != 0)); then
    cat "$driver_log"
  fi
  kill "$driver_pid" 2>/dev/null || true
  wait "$driver_pid" 2>/dev/null || true
  rm -f -- "$driver_log"
}
trap cleanup EXIT

for ((attempt = 0; attempt < 20; attempt++)); do
  if curl --fail --silent --max-time 1 "http://127.0.0.1:$driver_port/status" > /dev/null; then
    break
  fi
  kill -0 "$driver_pid"
  sleep 1
done
curl --fail --silent --show-error --max-time 3 "http://127.0.0.1:$driver_port/status" > /dev/null
kill -0 "$driver_pid"

chrome_args=()
if [[ -n "${CHROME_EXECUTABLE:-}" ]]; then
  # Flutter drive passes this flag to ChromeDriver as the browser binary.
  chrome_args+=(--chrome-binary="$CHROME_EXECUTABLE")
fi

flutter drive --no-pub -d web-server --headless --no-web-resources-cdn \
  --web-hostname=127.0.0.1 \
  --driver-port="$driver_port" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/lending_journey_test.dart "${chrome_args[@]}" "$@"
